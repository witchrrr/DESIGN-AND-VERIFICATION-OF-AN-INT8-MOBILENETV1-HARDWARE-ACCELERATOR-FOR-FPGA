`timescale 1ns/1ps
module bias_rom #(
    parameter ACC_W = 32,
    parameter ADDR_W = 6,
    parameter DEPTH = 64,
    parameter MEM_FILE = ""
)(
    input wire clk,
    input wire rd_en,
    input wire [ADDR_W-1:0] rd_addr,
    output reg signed [ACC_W-1:0] rd_data = {ACC_W{1'b0}}
);
    reg signed [ACC_W-1:0] mem [0:DEPTH-1];
    initial begin
        if (MEM_FILE != "") $readmemh(MEM_FILE, mem);
    end
    always @(posedge clk) begin
        if (rd_en) rd_data <= mem[rd_addr];
    end
endmodule