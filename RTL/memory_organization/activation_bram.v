`timescale 1ns/1ps


module activation_bram #(
    parameter DATA_W = 8,
    parameter DEPTH  = 16384
)(
    input wire clk,

    input wire wr_en,
    input wire [$clog2(DEPTH)-1:0] wr_addr,
    input wire signed [DATA_W-1:0] wr_data,

    input wire rd_en,
    input wire [$clog2(DEPTH)-1:0] rd_addr,
    output reg signed [DATA_W-1:0] rd_data
);

    localparam integer ADDR_W = $clog2(DEPTH);

    // --------------------------------------------------------
    // Force this memory toward Block RAM.
    // The top-level activation_bram_4bank supplies the
    // four independent physical banks.
    // --------------------------------------------------------
    (* ram_style = "block" *)
    reg signed [DATA_W-1:0] mem [0:DEPTH-1];

    // --------------------------------------------------------
    // Simple single-port synchronous RAM
    // --------------------------------------------------------
    always @(posedge clk) begin

        // WRITE
        if (wr_en) begin
            mem[wr_addr] <= wr_data;
        end

        // READ
        if (rd_en) begin
            rd_data <= mem[rd_addr];
        end

    end

endmodule
