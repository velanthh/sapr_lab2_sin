//      // verilator_coverage annotation
        `timescale 1ns/1ps
        
        module TB;
            localparam [31:0] BASE_ADDR = 32'h7000_0000;
 000982     reg pclk;
 000007     reg presetn;
 000063     reg [31:0] paddr;
 000032     reg [31:0] pwdata;
 000320     reg psel;
 000320     reg penable;
 000124     reg pwrite;
 000316     wire pready;
 000138     wire pslverr;
~000064     wire [31:0] prdata;
 000001     reg test_done;
            integer index;
            integer pass_count;
~000022     reg [31:0] expected_control;
~000022     reg [31:0] expected_result;
        
            apb_slave #(.BASE_ADDR(BASE_ADDR)) DUT (
                .pclk(pclk), .presetn(presetn), .paddr(paddr), .pwdata(pwdata),
                .psel(psel), .penable(penable), .pwrite(pwrite),
                .pready(pready), .pslverr(pslverr), .prdata(prdata)
            );
        
~000982     always #10 if (!test_done) pclk = ~pclk;
        
            // APB read/write tasks reused from laboratory work 1.
 000060     task apb_write;
                input [31:0] addr;
                input [31:0] data;
                input        expected_error;
 000060         begin
 000060             @(negedge pclk);
 000060             paddr = addr;
 000060             pwdata = data;
 000060             pwrite = 1'b1;
 000060             psel = 1'b1;
 000060             penable = 1'b0;
        
 000060             @(negedge pclk);
 000060             penable = 1'b1;
        
 000060             @(posedge pclk);
 000060             #1;
 000060             if (pready !== 1'b1)
                        $fatal(1, "APB write timeout: addr=0x%08h", addr);
 000060             if (pslverr !== expected_error)
                        $fatal(1, "APB write error mismatch: addr=0x%08h", addr);
        
 000060             @(negedge pclk);
 000060             psel = 1'b0;
 000060             penable = 1'b0;
 000060             pwrite = 1'b0;
                end
            endtask
        
 000098     task apb_read;
                input [31:0] addr;
                input [31:0] expected_data;
                input        expected_error;
 000098         begin
 000098             @(negedge pclk);
 000098             paddr = addr;
 000098             pwdata = 32'b0;
 000098             pwrite = 1'b0;
 000098             psel = 1'b1;
 000098             penable = 1'b0;
        
 000098             @(negedge pclk);
 000098             penable = 1'b1;
        
 000098             @(posedge pclk);
 000098             #1;
 000098             if (pready !== 1'b1)
                        $fatal(1, "APB read timeout: addr=0x%08h", addr);
 000098             if (pslverr !== expected_error)
                        $fatal(1, "APB read error mismatch: addr=0x%08h", addr);
 000098             if (!expected_error && prdata !== expected_data)
                        $fatal(1, "APB read mismatch: addr=0x%08h data=0x%08h expected=0x%08h",
                               addr, prdata, expected_data);
        
 000098             @(negedge pclk);
 000098             psel = 1'b0;
 000098             penable = 1'b0;
                end
            endtask
        
 000025     task check_angle;
                input [31:0] control_word;
                real sine_value;
                integer scaled_value;
                integer digit;
                integer decimal_value;
 000025         begin
                    // Independent reference: calculate sin and convert decimal digits to BCD.
 000025             sine_value = $sin($itor(control_word & 32'h7) * 3.141592653589793 / 4.0);
 000015             if (sine_value < 0.0)
 000010                 sine_value = -sine_value;
 000025             scaled_value = $rtoi(sine_value * 10000.0 + 0.5);
 000025             expected_result = 32'b0;
 000025             decimal_value = scaled_value;
 000200             for (digit = 0; digit < 8; digit = digit + 1) begin
 000200                 expected_result[digit*4 +: 4] = 4'(decimal_value % 10);
 000200                 decimal_value = decimal_value / 10;
                    end
 000025             expected_control = control_word & 32'h7;
 000015             if ((control_word & 32'h7) > 32'd4)
 000010                 expected_control = expected_control | 32'h8000_0000;
        
 000025             apb_write(BASE_ADDR, control_word, 1'b0);
 000025             apb_read(BASE_ADDR, expected_control, 1'b0);
 000025             apb_read(BASE_ADDR + 32'h04, expected_result, 1'b0);
 000025             pass_count = pass_count + 1;
 000025             $display("SIN index=%0d control=%08h result=%08h",
 000025                      control_word & 32'h7, expected_control, expected_result);
                end
            endtask
        
 000003     task reset_device;
 000003         begin
 000003             @(negedge pclk);
 000003             presetn = 1'b0;
 000003             psel = 1'b0;
 000003             penable = 1'b0;
 000003             pwrite = 1'b0;
 000006             repeat (2) @(posedge pclk);
 000003             @(negedge pclk);
 000003             presetn = 1'b1;
 000003             apb_read(BASE_ADDR, 32'b0, 1'b0);
 000003             apb_read(BASE_ADDR + 32'h04, 32'b0, 1'b0);
                end
            endtask
        
 000001     initial begin
 000001         pclk = 1'b0;
 000001         presetn = 1'b0;
 000001         paddr = 32'b0;
 000001         pwdata = 32'b0;
 000001         psel = 1'b0;
 000001         penable = 1'b0;
 000001         pwrite = 1'b0;
 000001         test_done = 1'b0;
 000001         pass_count = 0;
 000001         reset_device();
        
 000008         for (index = 0; index < 8; index = index + 1)
 000008             check_angle(index);
        
                // Reserved write bits are ignored, index is reduced modulo eight.
 000008         for (index = 0; index < 8; index = index + 1)
 000008             check_angle(32'hFFFF_FFF8 | index);
        
                // A write to the read-only result must preserve both registers.
 000001         check_angle(32'd5);
 000001         apb_write(BASE_ADDR + 32'h04, 32'hFFFF_FFFF, 1'b1);
 000001         apb_read(BASE_ADDR, 32'h8000_0005, 1'b0);
 000001         apb_read(BASE_ADDR + 32'h04, 32'h0000_7071, 1'b0);
 000001         apb_read(BASE_ADDR + 32'h08, 32'b0, 1'b1);
 000001         apb_write(BASE_ADDR + 32'h08, 32'hFFFF_FFFF, 1'b1);
 000001         apb_read(BASE_ADDR + 32'h01, 32'b0, 1'b1);
 000001         apb_write(BASE_ADDR + 32'h02, 32'b0, 1'b1);
 000001         apb_read(32'h7100_0000, 32'b0, 1'b1);
 000001         apb_write(32'h7100_0000, 32'b0, 1'b1);
        
                // Exercise every address bit, including high bits of the peripheral address.
 000032         for (index = 0; index < 32; index = index + 1) begin
 000031             if (index != 2) begin
 000031                 apb_read(BASE_ADDR ^ (32'b1 << index), 32'b0, 1'b1);
 000031                 apb_write(BASE_ADDR ^ (32'b1 << index), 32'b0, 1'b1);
                    end
                end
 000001         apb_read(BASE_ADDR, 32'h8000_0005, 1'b0);
 000001         apb_read(BASE_ADDR + 32'h04, 32'h0000_7071, 1'b0);
        
                // Idle and SETUP must not change stored data or signal completion.
 000001         @(negedge pclk);
 000001         paddr = BASE_ADDR;
 000001         pwdata = 32'd2;
 000001         pwrite = 1'b1;
 000001         psel = 1'b0;
 000001         penable = 1'b1;
 000001         @(posedge pclk);
 000001         #1;
 000001         if (pready !== 0 || pslverr !== 0 || prdata !== 0)
                    $fatal(1, "Response while peripheral is not selected");
 000001         @(negedge pclk);
 000001         psel = 1'b1;
 000001         penable = 1'b0;
 000003         repeat (3) @(posedge pclk);
 000001         #1;
 000001         if (pready !== 0 || pslverr !== 0 || prdata !== 0)
                    $fatal(1, "Response during SETUP");
 000001         @(negedge pclk);
 000001         psel = 1'b0;
 000001         pwrite = 1'b0;
 000001         apb_read(BASE_ADDR, 32'h8000_0005, 1'b0);
 000001         apb_read(BASE_ADDR + 32'h04, 32'h0000_7071, 1'b0);
        
                // Reset a nonzero negative result, then exercise all angles again.
 000001         reset_device();
 000008         for (index = 7; index >= 0; index = index - 1)
 000008             check_angle(index);
 000001         reset_device();
        
                // Reset has priority over an otherwise valid write.
 000001         @(negedge pclk);
 000001         presetn = 1'b0;
 000001         psel = 1'b1;
 000001         penable = 1'b1;
 000001         pwrite = 1'b1;
 000001         paddr = BASE_ADDR;
 000001         pwdata = 32'd6;
 000002         repeat (2) @(posedge pclk);
 000001         #1;
 000001         if (pready !== 0 || pslverr !== 0)
                    $fatal(1, "Response during reset");
 000001         @(negedge pclk);
 000001         psel = 1'b0;
 000001         penable = 1'b0;
 000001         pwrite = 1'b0;
 000001         presetn = 1'b1;
 000001         apb_read(BASE_ADDR, 32'b0, 1'b0);
 000001         apb_read(BASE_ADDR + 32'h04, 32'b0, 1'b0);
        
 000001         test_done = 1'b1;
 000001         $display("PASS: %0d angle checks, APB access and reset checks", pass_count);
        `ifdef BATCH_TEST
 000001         $finish;
        `else
                $stop;
        `endif
            end
        
%000000     initial begin
%000000         #100000;
%000000         if (!test_done)
                    $fatal(1, "Global test timeout");
            end
        endmodule
        
