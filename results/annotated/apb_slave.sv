//      // verilator_coverage annotation
        `timescale 1ns/1ps
        
        module apb_slave #(
            parameter [31:0] BASE_ADDR = 32'h7000_0000
        ) (
 000982     input wire pclk,
 000007     input wire presetn,
 000063     input wire [31:0] paddr,
 000032     input wire [31:0] pwdata,
 000320     input wire psel,
 000320     input wire penable,
 000124     input wire pwrite,
 000316     output wire pready,
 000138     output wire pslverr,
~000064     output reg [31:0] prdata
        );
            localparam [31:0] CONTROL_ADDR = BASE_ADDR;
            localparam [31:0] RESULT_ADDR = BASE_ADDR + 32'h04;
        
 000024     reg [2:0] angle_index;
~000024     reg [31:0] result_reg;
 000006     wire negative;
 000064     wire control_selected;
 000063     wire result_selected;
        
            assign control_selected = (paddr == CONTROL_ADDR);
            assign result_selected = (paddr == RESULT_ADDR);
            assign negative = angle_index[2] && (angle_index[1:0] != 2'b00);
            assign pready = presetn && psel && penable;
            assign pslverr = pready &&
                             (!control_selected && (!result_selected || pwrite));
        
 000025     function [31:0] sin_bcd;
                input [2:0] index;
 000025         begin
 000025             case (index)
 000003                 3'd0: sin_bcd = 32'h0000_0000;
 000003                 3'd1: sin_bcd = 32'h0000_7071;
 000003                 3'd2: sin_bcd = 32'h0001_0000;
 000003                 3'd3: sin_bcd = 32'h0000_7071;
 000003                 3'd4: sin_bcd = 32'h0000_0000;
 000004                 3'd5: sin_bcd = 32'h0000_7071;
 000003                 3'd6: sin_bcd = 32'h0001_0000;
 000003                 3'd7: sin_bcd = 32'h0000_7071;
                    endcase
                end
            endfunction
        
 000491     always @(posedge pclk) begin
 000009         if (!presetn) begin
 000009             angle_index <= 3'd0;
 000009             result_reg <= 32'h0000_0000;
 000457         end else if (pready && pwrite && control_selected) begin
 000025             angle_index <= pwdata[2:0];
 000025             result_reg <= sin_bcd(pwdata[2:0]);
                end
            end
        
 003269     always @(*) begin
 003269         prdata = 32'h0000_0000;
 002485         if (pready && !pwrite) begin
 000784             case (paddr)
 000256                 CONTROL_ADDR: prdata = {negative, 28'b0, angle_index};
 000256                 RESULT_ADDR: prdata = result_reg;
 000272                 default: prdata = 32'h0000_0000;
                    endcase
                end
            end
        endmodule
        
