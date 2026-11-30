`timescale 1ns/1ps

// ============================================================
// OPTIMIZED PACKED WEIGHT ROM
// ------------------------------------------------------------
// Logical interface is unchanged:
//
//   rd_addr -> one 32-bit packed word
//   rd_data = {weight[3], weight[2], weight[1], weight[0]}
//
// Physical storage:
//   4 independent 8-bit BRAMs
//
//   mem0 = bits [7:0]
//   mem1 = bits [15:8]
//   mem2 = bits [23:16]
//   mem3 = bits [31:24]
//
// IMPORTANT:
//   The four byte memories are loaded from four byte-wide .mem
//   files. This avoids keeping a second 32-bit initialization
//   memory in the synthesized design.
//
// Existing packed file:
//   weights_packed.mem
//
// Generated files:
//   weights_packed_b0.mem
//   weights_packed_b1.mem
//   weights_packed_b2.mem
//   weights_packed_b3.mem
//
// ============================================================

module weight_rom #(
    parameter DATA_W = 8,
    parameter ADDR_W = 17,
    parameter DEPTH  = 68176,

    parameter MEM_FILE_B0 =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b0.mem",

    parameter MEM_FILE_B1 =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b1.mem",

    parameter MEM_FILE_B2 =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b2.mem",

    parameter MEM_FILE_B3 =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b3.mem"
)(
    input wire               clk,
    input wire               rd_en,
    input wire [ADDR_W-1:0]  rd_addr,
    output reg [31:0]        rd_data = 32'd0
);

    // --------------------------------------------------------
    // Four simple byte-wide synchronous memories.
    // Each can map naturally into Block RAM.
    // --------------------------------------------------------
    (* ram_style = "block" *)
    reg [7:0] mem0 [0:DEPTH-1];

    (* ram_style = "block" *)
    reg [7:0] mem1 [0:DEPTH-1];

    (* ram_style = "block" *)
    reg [7:0] mem2 [0:DEPTH-1];

    (* ram_style = "block" *)
    reg [7:0] mem3 [0:DEPTH-1];

    // --------------------------------------------------------
    // Initialize each physical byte bank directly.
    // --------------------------------------------------------
    initial begin
        $readmemh(MEM_FILE_B0, mem0);
        $readmemh(MEM_FILE_B1, mem1);
        $readmemh(MEM_FILE_B2, mem2);
        $readmemh(MEM_FILE_B3, mem3);
    end

    // --------------------------------------------------------
    // One-cycle synchronous read, same behavior as the
    // original weight_rom.
    // --------------------------------------------------------
    always @(posedge clk) begin
        if (rd_en) begin
            rd_data <= {
                mem3[rd_addr],
                mem2[rd_addr],
                mem1[rd_addr],
                mem0[rd_addr]
            };
        end
    end
   

endmodule