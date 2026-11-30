//`timescale 1ns/1ps

//// ============================================================
//// PW1 QUANTIZER
////
//// Requantization:
////   y = round(acc * M_FIXED / 2^SHIFT)
//// followed by signed INT8 saturation.
////
//// M_FIXED is derived from:
////   input_activation_scale * weight_scale / output_scale
////
//// For PW1:
////   input scale  = 0.015809686165156326
////   weight scale = 0.0066213481069549805
////   output scale = 0.028237656345517618
////   M_FIXED      = 509507828
////   SHIFT        = 37
//// ============================================================
//module pw1_quantizer #(
//    parameter ACC_W  = 32,
//    parameter DATA_W = 8,
//    parameter signed [31:0] M_FIXED = 32'sd509507828,
//    parameter SHIFT = 37
//)(
//    input wire signed [ACC_W-1:0] accumulator,
//    input wire valid_in,

//    output reg signed [DATA_W-1:0] output_data,
//    output reg valid_out
//);

//    reg signed [63:0] product;
//    reg signed [63:0] scaled;
//    reg signed [63:0] rounded;

//    always @* begin
//        product = accumulator * M_FIXED;

//        if (SHIFT > 0)
//            rounded = product + (64'sd1 <<< (SHIFT-1));
//        else
//            rounded = product;

//        if (SHIFT > 0)
//            scaled = rounded >>> SHIFT;
//        else
//            scaled = rounded;

//        if (scaled > 127)
//            output_data = 8'sd127;
//        else if (scaled <= 0)
//            output_data = 8'sd0;
//        else
//            output_data = scaled[DATA_W-1:0];

//        valid_out = valid_in;
//    end

//endmodule
`timescale 1ns/1ps

// ============================================================
// PW1 QUANTIZER (FIXED ROUNDING SHIFT)
// Requantization:
//   y = round(acc * M_FIXED / 2^SHIFT)
// followed by INT8 saturation & ReLU (clamp to [0, 127]).
// ============================================================
`timescale 1ns/1ps

module pw1_quantizer #(
    parameter ACC_W  = 32,
    parameter DATA_W = 8,
    parameter signed [31:0] M_FIXED = 32'sd509507828,
    parameter SHIFT = 37
)(
    input wire signed [ACC_W-1:0] accumulator,
    input wire valid_in,

    output reg signed [DATA_W-1:0] output_data,
    output reg valid_out
);

    reg signed [63:0] product;
    reg signed [63:0] scaled;
    reg signed [63:0] rounded;

    // Explicit 64-bit unsigned shift offset for 0.5 rounding constant
    wire [63:0] round_offset = (SHIFT > 0) ? (64'd1 << (SHIFT - 1)) : 64'd0;

    always @* begin
        // Explicitly sign-extend 32-bit accumulator to 64-bit before multiplication
        product = $signed({{(64-ACC_W){accumulator[ACC_W-1]}}, accumulator}) * $signed(M_FIXED);

        if (SHIFT > 0)
            rounded = product + $signed(round_offset);
        else
            rounded = product;

        if (SHIFT > 0)
            scaled = rounded >>> SHIFT;
        else
            scaled = rounded;

        // ReLU + INT8 Saturation [0, 127]
        if (scaled > 127)
            output_data = 8'sd127;
        else if (scaled <= 0)
            output_data = 8'sd0;
        else
            output_data = scaled[DATA_W-1:0];

        valid_out = valid_in;
    end

endmodule 