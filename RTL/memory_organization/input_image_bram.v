`timescale 1ns/1ps

module input_image_bram #(
    parameter DATA_W = 8,
    parameter DEPTH = 3072,
    parameter MEM_FILE = "D:/mobilenetv1_fpga/fpga_mem/input/input_image.mem"
)(
    input wire clk,
    input wire wr_en,
    input wire [$clog2(DEPTH)-1:0] wr_addr,
    input wire signed [DATA_W-1:0] wr_data,
    input wire rd_en,
    input wire [$clog2(DEPTH)-1:0] rd_addr,
    output reg signed [DATA_W-1:0] rd_data
);

    reg signed [DATA_W-1:0] mem [0:DEPTH-1];

    always @(posedge clk) begin
        if (wr_en)
            mem[wr_addr] <= wr_data;

        if (rd_en)
            rd_data <= mem[rd_addr];
    end

    // Load a default image at FPGA configuration; UART may overwrite it.
    initial begin
        if (MEM_FILE != "")
            $readmemh(MEM_FILE, mem);

        $display("==============================================");
        $display("INPUT MEM FILE = %s", MEM_FILE);
        $display("mem[0] = %h", mem[0]);
        $display("mem[1] = %h", mem[1]);
        $display("mem[2] = %h", mem[2]);
        $display("mem[3] = %h", mem[3]);
        $display("==============================================");
    end

endmodule
