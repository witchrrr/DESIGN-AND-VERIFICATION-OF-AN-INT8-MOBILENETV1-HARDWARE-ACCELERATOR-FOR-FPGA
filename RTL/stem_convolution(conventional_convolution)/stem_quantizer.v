`timescale 1ns/1ps

// ============================================================
// STEM QUANTIZER
// Exact timing intent of the original S_REQUANT/S_WRITE stages.
// ============================================================
module stem_quantizer #(
    parameter DATA_W = 8,
    parameter ACC_W  = 32,
    parameter signed [31:0] M_FIXED = 32'sd2146573480,
    parameter SHIFT = 40
)(
    input wire clk,
    input wire reset,
    input wire requant_enable,
    input wire signed [ACC_W-1:0] accumulator,
    output reg signed [63:0] requant_value,
    output wire signed [DATA_W-1:0] output_data
);
    // Full 64-bit signed product. Both operands are signed, so they are
    // sign-extended to 64 bits before the multiply.
    // SHIFT is normally > 31, so this must NOT be narrowed to 32 bits.
    wire signed [63:0] requant_product = accumulator * $signed(M_FIXED);

    always @(posedge clk) begin
        if (reset) begin
            requant_value <= 64'sd0;
        end
        else if (requant_enable) begin
            requant_value <= (requant_product + (64'sd1 <<< (SHIFT-1))) >>> SHIFT;
        end
    end

    // During the following S_WRITE cycle requant_value is already registered.
    // This preserves the original engine's two-stage timing.
    assign output_data =
        (requant_value <= 0) ? {DATA_W{1'b0}} :
        (requant_value >= 127) ? 8'sd127 :
        requant_value[DATA_W-1:0];
endmodule