`timescale 1ns/1ps

module apb_slave #(
    parameter [31:0] BASE_ADDR = 32'h7000_0000
) (
    input wire pclk,
    input wire presetn,
    input wire [31:0] paddr,
    input wire [31:0] pwdata,
    input wire psel,
    input wire penable,
    input wire pwrite,
    output wire pready,
    output wire pslverr,
    output reg [31:0] prdata
);
    localparam [31:0] CONTROL_ADDR = BASE_ADDR;
    localparam [31:0] RESULT_ADDR = BASE_ADDR + 32'h04;

    reg [2:0] angle_index;
    reg [31:0] result_reg;
    wire negative;
    wire control_selected;
    wire result_selected;

    assign control_selected = (paddr == CONTROL_ADDR);
    assign result_selected = (paddr == RESULT_ADDR);
    assign negative = angle_index[2] && (angle_index[1:0] != 2'b00);
    assign pready = presetn && psel && penable;
    assign pslverr = pready &&
                     (!control_selected && (!result_selected || pwrite));

    function [31:0] sin_bcd;
        input [2:0] index;
        begin
            case (index)
                3'd0: sin_bcd = 32'h0000_0000;
                3'd1: sin_bcd = 32'h0000_7071;
                3'd2: sin_bcd = 32'h0001_0000;
                3'd3: sin_bcd = 32'h0000_7071;
                3'd4: sin_bcd = 32'h0000_0000;
                3'd5: sin_bcd = 32'h0000_7071;
                3'd6: sin_bcd = 32'h0001_0000;
                3'd7: sin_bcd = 32'h0000_7071;
            endcase
        end
    endfunction

    always @(posedge pclk) begin
        if (!presetn) begin
            angle_index <= 3'd0;
            result_reg <= 32'h0000_0000;
        end else if (pready && pwrite && control_selected) begin
            angle_index <= pwdata[2:0];
            result_reg <= sin_bcd(pwdata[2:0]);
        end
    end

    always @(*) begin
        prdata = 32'h0000_0000;
        if (pready && !pwrite) begin
            case (paddr)
                CONTROL_ADDR: prdata = {negative, 28'b0, angle_index};
                RESULT_ADDR: prdata = result_reg;
                default: prdata = 32'h0000_0000;
            endcase
        end
    end
endmodule
