`timescale 1ns/1ps

// ============================================================
// POINTWISE 4-MAC ADDRESS GENERATOR
// Four consecutive input channels are read for each MAC cycle.
// Activation: channel * PIXELS + pixel
// Weight:     output_channel * IN_CHANNELS + input_channel
// ============================================================
module pw1_address_gen_4mac #(
    parameter IN_CHANNELS = 64,
    parameter IMG_W = 32
)(
    input wire [9:0] pixel_idx,
    input wire [7:0] in_ch,
    input wire [7:0] out_ch,
    output wire [15:0] input_addr0, input_addr1, input_addr2, input_addr3,
    output wire [15:0] weight_addr0, weight_addr1, weight_addr2, weight_addr3,
    output wire [7:0] bias_addr,
    output wire [15:0] output_addr
);
    localparam integer PIXELS = IMG_W*IMG_W;
    assign input_addr0 = in_ch*PIXELS + pixel_idx;
    assign input_addr1 = (in_ch+1)*PIXELS + pixel_idx;
    assign input_addr2 = (in_ch+2)*PIXELS + pixel_idx;
    assign input_addr3 = (in_ch+3)*PIXELS + pixel_idx;

    assign weight_addr0 = out_ch*IN_CHANNELS + in_ch;
    assign weight_addr1 = out_ch*IN_CHANNELS + in_ch + 1;
    assign weight_addr2 = out_ch*IN_CHANNELS + in_ch + 2;
    assign weight_addr3 = out_ch*IN_CHANNELS + in_ch + 3;
    assign bias_addr = out_ch;
    assign output_addr = out_ch*PIXELS + pixel_idx;
endmodule
