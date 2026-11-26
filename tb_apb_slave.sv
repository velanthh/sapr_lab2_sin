`timescale 1ns/1ps

module TB;
    localparam [31:0] BASE_ADDR = 32'h7000_0000;
    reg pclk;
    reg presetn;
    reg [31:0] paddr;
    reg [31:0] pwdata;
    reg psel;
    reg penable;
    reg pwrite;
    wire pready;
    wire pslverr;
    wire [31:0] prdata;
    reg test_done;
    integer index;
    integer pass_count;
    reg [31:0] expected_control;
    reg [31:0] expected_result;

    apb_slave #(.BASE_ADDR(BASE_ADDR)) DUT (
        .pclk(pclk), .presetn(presetn), .paddr(paddr), .pwdata(pwdata),
        .psel(psel), .penable(penable), .pwrite(pwrite),
        .pready(pready), .pslverr(pslverr), .prdata(prdata)
    );

    always #10 if (!test_done) pclk = ~pclk;

    // APB read/write tasks reused from laboratory work 1.
    task apb_write;
        input [31:0] addr;
        input [31:0] data;
        input        expected_error;
        begin
            @(negedge pclk);
            paddr = addr;
            pwdata = data;
            pwrite = 1'b1;
            psel = 1'b1;
            penable = 1'b0;

            @(negedge pclk);
            penable = 1'b1;

            @(posedge pclk);
            #1;
            if (pready !== 1'b1)
                $fatal(1, "APB write timeout: addr=0x%08h", addr);
            if (pslverr !== expected_error)
                $fatal(1, "APB write error mismatch: addr=0x%08h", addr);

            @(negedge pclk);
            psel = 1'b0;
            penable = 1'b0;
            pwrite = 1'b0;
        end
    endtask

    task apb_read;
        input [31:0] addr;
        input [31:0] expected_data;
        input        expected_error;
        begin
            @(negedge pclk);
            paddr = addr;
            pwdata = 32'b0;
            pwrite = 1'b0;
            psel = 1'b1;
            penable = 1'b0;

            @(negedge pclk);
            penable = 1'b1;

            @(posedge pclk);
            #1;
            if (pready !== 1'b1)
                $fatal(1, "APB read timeout: addr=0x%08h", addr);
            if (pslverr !== expected_error)
                $fatal(1, "APB read error mismatch: addr=0x%08h", addr);
            if (!expected_error && prdata !== expected_data)
                $fatal(1, "APB read mismatch: addr=0x%08h data=0x%08h expected=0x%08h",
                       addr, prdata, expected_data);

            @(negedge pclk);
            psel = 1'b0;
            penable = 1'b0;
        end
    endtask

    task check_angle;
        input [31:0] control_word;
        real sine_value;
        integer scaled_value;
        integer digit;
        integer decimal_value;
        begin
            // Independent reference: calculate sin and convert decimal digits to BCD.
            sine_value = $sin($itor(control_word & 32'h7) * 3.141592653589793 / 4.0);
            if (sine_value < 0.0)
                sine_value = -sine_value;
            scaled_value = $rtoi(sine_value * 10000.0 + 0.5);
            expected_result = 32'b0;
            decimal_value = scaled_value;
            for (digit = 0; digit < 8; digit = digit + 1) begin
                expected_result[digit*4 +: 4] = 4'(decimal_value % 10);
                decimal_value = decimal_value / 10;
            end
            expected_control = control_word & 32'h7;
            if ((control_word & 32'h7) > 32'd4)
                expected_control = expected_control | 32'h8000_0000;

            apb_write(BASE_ADDR, control_word, 1'b0);
            apb_read(BASE_ADDR, expected_control, 1'b0);
            apb_read(BASE_ADDR + 32'h04, expected_result, 1'b0);
            pass_count = pass_count + 1;
            $display("SIN index=%0d control=%08h result=%08h",
                     control_word & 32'h7, expected_control, expected_result);
        end
    endtask

    task reset_device;
        begin
            @(negedge pclk);
            presetn = 1'b0;
            psel = 1'b0;
            penable = 1'b0;
            pwrite = 1'b0;
            repeat (2) @(posedge pclk);
            @(negedge pclk);
            presetn = 1'b1;
            apb_read(BASE_ADDR, 32'b0, 1'b0);
            apb_read(BASE_ADDR + 32'h04, 32'b0, 1'b0);
        end
    endtask

    initial begin
        pclk = 1'b0;
        presetn = 1'b0;
        paddr = 32'b0;
        pwdata = 32'b0;
        psel = 1'b0;
        penable = 1'b0;
        pwrite = 1'b0;
        test_done = 1'b0;
        pass_count = 0;
        reset_device();

        for (index = 0; index < 8; index = index + 1)
            check_angle(index);

        // Reserved write bits are ignored, index is reduced modulo eight.
        for (index = 0; index < 8; index = index + 1)
            check_angle(32'hFFFF_FFF8 | index);

        // A write to the read-only result must preserve both registers.
        check_angle(32'd5);
        apb_write(BASE_ADDR + 32'h04, 32'hFFFF_FFFF, 1'b1);
        apb_read(BASE_ADDR, 32'h8000_0005, 1'b0);
        apb_read(BASE_ADDR + 32'h04, 32'h0000_7071, 1'b0);
        apb_read(BASE_ADDR + 32'h08, 32'b0, 1'b1);
        apb_write(BASE_ADDR + 32'h08, 32'hFFFF_FFFF, 1'b1);
        apb_read(BASE_ADDR + 32'h01, 32'b0, 1'b1);
        apb_write(BASE_ADDR + 32'h02, 32'b0, 1'b1);
        apb_read(32'h7100_0000, 32'b0, 1'b1);
        apb_write(32'h7100_0000, 32'b0, 1'b1);

        // Exercise every address bit, including high bits of the peripheral address.
        for (index = 0; index < 32; index = index + 1) begin
            if (index != 2) begin
                apb_read(BASE_ADDR ^ (32'b1 << index), 32'b0, 1'b1);
                apb_write(BASE_ADDR ^ (32'b1 << index), 32'b0, 1'b1);
            end
        end
        apb_read(BASE_ADDR, 32'h8000_0005, 1'b0);
        apb_read(BASE_ADDR + 32'h04, 32'h0000_7071, 1'b0);

        // Idle and SETUP must not change stored data or signal completion.
        @(negedge pclk);
        paddr = BASE_ADDR;
        pwdata = 32'd2;
        pwrite = 1'b1;
        psel = 1'b0;
        penable = 1'b1;
        @(posedge pclk);
        #1;
        if (pready !== 0 || pslverr !== 0 || prdata !== 0)
            $fatal(1, "Response while peripheral is not selected");
        @(negedge pclk);
        psel = 1'b1;
        penable = 1'b0;
        repeat (3) @(posedge pclk);
        #1;
        if (pready !== 0 || pslverr !== 0 || prdata !== 0)
            $fatal(1, "Response during SETUP");
        @(negedge pclk);
        psel = 1'b0;
        pwrite = 1'b0;
        apb_read(BASE_ADDR, 32'h8000_0005, 1'b0);
        apb_read(BASE_ADDR + 32'h04, 32'h0000_7071, 1'b0);

        // Reset a nonzero negative result, then exercise all angles again.
        reset_device();
        for (index = 7; index >= 0; index = index - 1)
            check_angle(index);
        reset_device();

        // Reset has priority over an otherwise valid write.
        @(negedge pclk);
        presetn = 1'b0;
        psel = 1'b1;
        penable = 1'b1;
        pwrite = 1'b1;
        paddr = BASE_ADDR;
        pwdata = 32'd6;
        repeat (2) @(posedge pclk);
        #1;
        if (pready !== 0 || pslverr !== 0)
            $fatal(1, "Response during reset");
        @(negedge pclk);
        psel = 1'b0;
        penable = 1'b0;
        pwrite = 1'b0;
        presetn = 1'b1;
        apb_read(BASE_ADDR, 32'b0, 1'b0);
        apb_read(BASE_ADDR + 32'h04, 32'b0, 1'b0);

        test_done = 1'b1;
        $display("PASS: %0d angle checks, APB access and reset checks", pass_count);
`ifdef BATCH_TEST
        $finish;
`else
        $stop;
`endif
    end

    initial begin
        #100000;
        if (!test_done)
            $fatal(1, "Global test timeout");
    end
endmodule
