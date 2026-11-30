`timescale 1ns/1ps
// ============================================================
// DW1 QUANTIZER
// Exact extraction of the original requantization, ReLU and
// INT8 saturation.
// ============================================================
module dw1_quantizer #(
    parameter DATA_W = 8,
    parameter ACC_W = 32,
    parameter M_FIXED = 32'd2094241263,
    parameter SHIFT = 37
)(
    input wire clk,
    input wire reset,

    input wire requant_enable,
    input wire signed [ACC_W-1:0] final_accumulator,

    output reg signed [DATA_W-1:0] output_data,
    output reg signed [ACC_W-1:0] requant_value
);

    reg signed [63:0] requant_product;
    reg signed [63:0] requant_shifted;

    always @(posedge clk) begin
        if (reset) begin
            requant_value <= 32'sd0;
            requant_product <= 64'sd0;
            requant_shifted <= 64'sd0;
            output_data <= 8'sd0;
        end
        else if (requant_enable) begin
            requant_product =
                final_accumulator * $signed(M_FIXED);

            requant_shifted =
                (requant_product + (64'sd1 <<< (SHIFT-1))) >>> SHIFT;

            requant_value <= requant_shifted[ACC_W-1:0];

            if (requant_shifted <= 0)
                output_data <= 8'sd0;
            else if (requant_shifted > 127)
                output_data <= 8'sd127;
            else
                output_data <= requant_shifted[DATA_W-1:0];
        end
    end
endmodule
