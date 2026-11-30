`timescale 1ns/1ps

// ============================================================
// STEM TOP - 4 MACs / cycle
//
// Function:
//   3 x 32 x 32 input
//        |
//        v
//   3x3 convolution
//        |
//        v
//   64 x 32 x 32 output
//        |
//        v
//   Requantization + ReLU
//
// External memory interface:
//   - 4 input read ports
//   - 4 weight read ports
//   - 1 bias read port
//
// The four ports may be implemented using replicated
// BRAM/ROM memories.
//
// IMPORTANT:
//   This module contains NO simulation-only debug logic.
// ============================================================

module stem_top #(
    parameter DATA_W = 8,
    parameter ACC_W  = 32,

    parameter IMG_W  = 32,
    parameter CIN    = 3,
    parameter COUT   = 64,

    parameter DEBUG_ONE_PIXEL = 0,

    // --------------------------------------------------------
    // STEM requantization parameters
    // --------------------------------------------------------
    parameter signed [31:0] M_FIXED = 32'sd2146573480,
    parameter SHIFT = 40
)(
    input wire clk,
    input wire reset,
    input wire start,

    // ========================================================
    // INPUT IMAGE READ PORT 0
    // ========================================================

    output wire [11:0] image_rd_addr0,
    output wire        image_rd_en0,

    input wire signed [DATA_W-1:0] image_rd_data0,

    // ========================================================
    // INPUT IMAGE READ PORT 1
    // ========================================================

    output wire [11:0] image_rd_addr1,
    output wire        image_rd_en1,

    input wire signed [DATA_W-1:0] image_rd_data1,

    // ========================================================
    // INPUT IMAGE READ PORT 2
    // ========================================================

    output wire [11:0] image_rd_addr2,
    output wire        image_rd_en2,

    input wire signed [DATA_W-1:0] image_rd_data2,

    // ========================================================
    // INPUT IMAGE READ PORT 3
    // ========================================================

    output wire [11:0] image_rd_addr3,
    output wire        image_rd_en3,

    input wire signed [DATA_W-1:0] image_rd_data3,

    // ========================================================
    // WEIGHT READ PORT 0
    // ========================================================

    output wire [10:0] weight_rd_addr0,
    output wire        weight_rd_en0,

    input wire signed [DATA_W-1:0] weight_rd_data0,

    // ========================================================
    // WEIGHT READ PORT 1
    // ========================================================

    output wire [10:0] weight_rd_addr1,
    output wire        weight_rd_en1,

    input wire signed [DATA_W-1:0] weight_rd_data1,

    // ========================================================
    // WEIGHT READ PORT 2
    // ========================================================

    output wire [10:0] weight_rd_addr2,
    output wire        weight_rd_en2,

    input wire signed [DATA_W-1:0] weight_rd_data2,

    // ========================================================
    // WEIGHT READ PORT 3
    // ========================================================

    output wire [10:0] weight_rd_addr3,
    output wire        weight_rd_en3,

    input wire signed [DATA_W-1:0] weight_rd_data3,

    // ========================================================
    // BIAS READ PORT
    // ========================================================

    output wire [5:0] bias_rd_addr,
    output wire       bias_rd_en,

    input wire signed [ACC_W-1:0] bias_rd_data,

    // ========================================================
    // OUTPUT WRITE PORT
    // ========================================================

    output wire [15:0] output_wr_addr,

    output wire signed [DATA_W-1:0] output_wr_data,

    output wire output_wr_en,

    // ========================================================
    // STATUS
    // ========================================================

    output wire busy,
    output wire done
);

    // ========================================================
    // CONTROLLER SIGNALS
    // ========================================================

    wire [5:0] out_x;
    wire [5:0] out_y;
    wire [5:0] out_ch;

    wire [4:0] mac_idx;

    wire bias_request;
    wire mac_request;
    wire mac_enable;
    wire mac_final;

    wire bias_load;
    wire requant_enable;
    wire write_request;

    // ========================================================
    // PIXEL VALID SIGNALS
    //
    // Address generator produces valid signals associated
    // with the requested input pixels.
    //
    // Because image/weight memories are synchronous,
    // valid is delayed by one clock before reaching MAC.
    // ========================================================

    wire pixel_valid0_c;
    wire pixel_valid1_c;
    wire pixel_valid2_c;
    wire pixel_valid3_c;

    reg pixel_valid0_d;
    reg pixel_valid1_d;
    reg pixel_valid2_d;
    reg pixel_valid3_d;

    always @(posedge clk) begin

        if (reset) begin

            pixel_valid0_d <= 1'b0;
            pixel_valid1_d <= 1'b0;
            pixel_valid2_d <= 1'b0;
            pixel_valid3_d <= 1'b0;

        end
        else if (mac_request) begin

            pixel_valid0_d <= pixel_valid0_c;
            pixel_valid1_d <= pixel_valid1_c;
            pixel_valid2_d <= pixel_valid2_c;
            pixel_valid3_d <= pixel_valid3_c;

        end

    end

    // ========================================================
    // STEM CONTROLLER
    // ========================================================

    stem_controller #(
        .IMG_W(IMG_W),
        .CIN(CIN),
        .COUT(COUT),
        .DEBUG_ONE_PIXEL(DEBUG_ONE_PIXEL)
    ) u_controller (

        .clk(clk),
        .reset(reset),
        .start(start),

        .busy(busy),
        .done(done),

        .out_x(out_x),
        .out_y(out_y),
        .out_ch(out_ch),

        .mac_idx(mac_idx),

        .bias_request(bias_request),
        .mac_request(mac_request),
        .mac_enable(mac_enable),
        .mac_final(mac_final),

        .bias_load(bias_load),
        .requant_enable(requant_enable),
        .write_request(write_request)
    );

    // ========================================================
    // STEM ADDRESS GENERATOR
    // ========================================================

    stem_address_gen #(
        .IMG_W(IMG_W),
        .CIN(CIN),
        .COUT(COUT)
    ) u_address_gen (

        .out_x(out_x),
        .out_y(out_y),
        .out_ch(out_ch),

        .mac_idx(mac_idx),

        .bias_request(bias_request),
        .mac_request(mac_request),
        .write_request(write_request),

        // ----------------------------------------------------
        // Input image
        // ----------------------------------------------------

        .image_rd_addr0(image_rd_addr0),
        .image_rd_addr1(image_rd_addr1),
        .image_rd_addr2(image_rd_addr2),
        .image_rd_addr3(image_rd_addr3),

        .image_rd_en0(image_rd_en0),
        .image_rd_en1(image_rd_en1),
        .image_rd_en2(image_rd_en2),
        .image_rd_en3(image_rd_en3),

        // ----------------------------------------------------
        // Weights
        // ----------------------------------------------------

        .weight_rd_addr0(weight_rd_addr0),
        .weight_rd_addr1(weight_rd_addr1),
        .weight_rd_addr2(weight_rd_addr2),
        .weight_rd_addr3(weight_rd_addr3),

        .weight_rd_en0(weight_rd_en0),
        .weight_rd_en1(weight_rd_en1),
        .weight_rd_en2(weight_rd_en2),
        .weight_rd_en3(weight_rd_en3),

        // ----------------------------------------------------
        // Bias
        // ----------------------------------------------------

        .bias_rd_addr(bias_rd_addr),
        .bias_rd_en(bias_rd_en),

        // ----------------------------------------------------
        // Output
        // ----------------------------------------------------

        .output_wr_addr(output_wr_addr),
        .output_wr_en(output_wr_en),

        // ----------------------------------------------------
        // Pixel valid
        // ----------------------------------------------------

        .pixel_valid0(pixel_valid0_c),
        .pixel_valid1(pixel_valid1_c),
        .pixel_valid2(pixel_valid2_c),
        .pixel_valid3(pixel_valid3_c)
    );

    // ========================================================
    // STEM MAC DATAPATH
    // ========================================================

    wire signed [ACC_W-1:0] final_accumulator;

    stem_mac #(
        .DATA_W(DATA_W),
        .ACC_W(ACC_W)
    ) u_mac (

        .clk(clk),
        .reset(reset),

        // ----------------------------------------------------
        // Bias
        // ----------------------------------------------------

        .bias_load(bias_load),
        .bias_data(bias_rd_data),

        // ----------------------------------------------------
        // MAC control
        // ----------------------------------------------------

        .mac_enable(mac_enable),
        .mac_final(mac_final),

        // ----------------------------------------------------
        // Delayed pixel-valid
        // ----------------------------------------------------

        .pixel_valid0(pixel_valid0_d),
        .pixel_valid1(pixel_valid1_d),
        .pixel_valid2(pixel_valid2_d),
        .pixel_valid3(pixel_valid3_d),

        // ----------------------------------------------------
        // Input data
        // ----------------------------------------------------

        .pixel_data0(image_rd_data0),
        .pixel_data1(image_rd_data1),
        .pixel_data2(image_rd_data2),
        .pixel_data3(image_rd_data3),

        // ----------------------------------------------------
        // Weight data
        // ----------------------------------------------------

        .weight_data0(weight_rd_data0),
        .weight_data1(weight_rd_data1),
        .weight_data2(weight_rd_data2),
        .weight_data3(weight_rd_data3),

        // ----------------------------------------------------
        // Individual accumulators
        //
        // Not required externally.
        // ----------------------------------------------------

        .accumulator0(),
        .accumulator1(),
        .accumulator2(),
        .accumulator3(),

        // ----------------------------------------------------
        // Final accumulator
        // ----------------------------------------------------

        .final_accumulator(final_accumulator)
    );

    // ========================================================
    // REQUANTIZER
    // ========================================================

    wire signed [63:0] requant_value;

    wire signed [DATA_W-1:0] quantized_data;

    stem_quantizer #(
        .DATA_W(DATA_W),
        .ACC_W(ACC_W),
        .M_FIXED(M_FIXED),
        .SHIFT(SHIFT)
    ) u_quantizer (

        .clk(clk),
        .reset(reset),

        .requant_enable(requant_enable),

        .accumulator(final_accumulator),

        .requant_value(requant_value),

        .output_data(quantized_data)
    );

    // ========================================================
    // FINAL OUTPUT
    // ========================================================

    assign output_wr_data = quantized_data;

endmodule