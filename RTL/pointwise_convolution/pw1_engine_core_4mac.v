`timescale 1ns/1ps

// ============================================================
// POINTWISE 4-MAC PIPELINED ENGINE
//
// Loop ordering:
//
//   pixel
//       output channel
//           input channel groups of 4
//
// For every output pixel/channel:
//
//   in_ch = 0,4,8,...,IN_CHANNELS-4
//
// Memory pipeline:
//
//   Cycle N   : issue READ
//   Cycle N+1 : accumulate returned data
//
// The controller provides delayed accumulation coordinates:
//
//   accum_out_ch
//   accum_pixel_idx
//
// These correspond to the data being accumulated.
// ============================================================

module pw1_engine_core_4mac #(
    parameter DATA_W=8,
    parameter ACC_W=32,
    parameter IMG_W=32,
    parameter OUT_W=32,

    parameter IN_CHANNELS=64,
    parameter OUT_CHANNELS=64,

    parameter M_FIXED=32'sd509507828,
    parameter SHIFT=37,

    parameter DEBUG_ONE_PIXEL=0
)(
    input wire clk,
    input wire reset,
    input wire start,

    // --------------------------------------------------------
    // Activation memory
    // --------------------------------------------------------

    output wire [15:0]
        input_addr0,
        input_addr1,
        input_addr2,
        input_addr3,

    output wire input_rd_en,

    input wire signed [DATA_W-1:0]
        input_rd_data0,
        input_rd_data1,
        input_rd_data2,
        input_rd_data3,

    // --------------------------------------------------------
    // Weight memory
    // --------------------------------------------------------

    output wire [15:0]
        weight_addr0,
        weight_addr1,
        weight_addr2,
        weight_addr3,

    output wire weight_rd_en,

    input wire signed [DATA_W-1:0]
        weight_rd_data0,
        weight_rd_data1,
        weight_rd_data2,
        weight_rd_data3,

    // --------------------------------------------------------
    // Bias
    // --------------------------------------------------------

    output wire [7:0] bias_addr,

    output wire bias_rd_en,

    input wire signed [ACC_W-1:0] bias_rd_data,

    // --------------------------------------------------------
    // Output
    // --------------------------------------------------------

    output wire [15:0] output_addr,

    output wire signed [DATA_W-1:0] output_data,

    output wire output_wr_en,

    output wire busy,

    output wire done
);


    // ========================================================
    // CONSTANTS
    // ========================================================

    localparam integer PIXELS = IMG_W * IMG_W;


    // ========================================================
    // CONTROLLER SIGNALS
    // ========================================================

    wire issue_read;

    wire accum_valid;
    wire accum_first;
    wire accum_last;

    wire [7:0] in_ch;
    wire [7:0] out_ch;
    wire [9:0] pixel_idx;

    // --------------------------------------------------------
    // Delayed coordinates
    //
    // These correspond to the READ data currently entering
    // the accumulator.
    // --------------------------------------------------------

    wire [7:0] accum_out_ch;
    wire [9:0] accum_pixel_idx;

    // --------------------------------------------------------
    // Coordinates belonging to the READ actually being issued
    // this cycle (issue_read is registered, one cycle behind
    // the controller's decision -- in_ch/out_ch/pixel_idx have
    // already advanced to the NEXT group by then, so the
    // address generator must use these delayed copies instead).
    // --------------------------------------------------------

    wire [7:0] in_ch_d;
    wire [7:0] out_ch_d;
    wire [9:0] pixel_idx_d;


    // ========================================================
    // CONTROLLER
    // ========================================================

    pw1_controller_4mac #(
        .IN_CHANNELS(IN_CHANNELS),
        .OUT_CHANNELS(OUT_CHANNELS),
        .PIXELS(PIXELS),
        .DEBUG_ONE_PIXEL(DEBUG_ONE_PIXEL)
    )
    u_ctrl (
        .clk(clk),
        .reset(reset),
        .start(start),

        .busy(busy),
        .done(done),

        .issue_read(issue_read),

        .accum_valid(accum_valid),
        .accum_first(accum_first),
        .accum_last(accum_last),

        .in_ch(in_ch),
        .out_ch(out_ch),
        .pixel_idx(pixel_idx),

        .accum_out_ch(accum_out_ch),
        .accum_pixel_idx(accum_pixel_idx),

        .in_ch_d(in_ch_d),
        .out_ch_d(out_ch_d),
        .pixel_idx_d(pixel_idx_d)
    );


    // ========================================================
    // ADDRESS GENERATOR
    //
    // FIX: uses the DELAYED (_d) coordinates, not the live
    // in_ch/out_ch/pixel_idx. issue_read (which gates the
    // actual memory request) is a registered signal, one cycle
    // behind the controller's decision -- by the time
    // issue_read goes high, in_ch/out_ch/pixel_idx have already
    // advanced to the NEXT group. The _d copies are captured
    // at the same cycle as issue_d/first_d/last_d (i.e. before
    // the advance), so they correctly describe whichever group
    // issue_read is actually requesting this cycle.
    // ========================================================

    pw1_address_gen_4mac #(
        .IN_CHANNELS(IN_CHANNELS),
        .IMG_W(IMG_W)
    )
    u_addr (
        .pixel_idx(pixel_idx_d),
        .in_ch(in_ch_d),
        .out_ch(out_ch_d),

        .input_addr0(input_addr0),
        .input_addr1(input_addr1),
        .input_addr2(input_addr2),
        .input_addr3(input_addr3),

        .weight_addr0(weight_addr0),
        .weight_addr1(weight_addr1),
        .weight_addr2(weight_addr2),
        .weight_addr3(weight_addr3),

        .bias_addr(bias_addr),

        // Output address is no longer needed by the engine.
        // The final address is reconstructed from delayed
        // accumulation coordinates.
        .output_addr()
    );


    // ========================================================
    // MEMORY ENABLES
    // ========================================================

    assign input_rd_en  = issue_read;

    assign weight_rd_en = issue_read;


    // ========================================================
    // BIAS ENABLE
    //
    // Bias is required only for the first input-channel
    // group of every output channel.
    //
    // FIX: uses in_ch_d (delayed), matching the address
    // generator above -- in_ch alone would check the WRONG
    // (already-advanced) group against zero.
    // ========================================================

    assign bias_rd_en =
        issue_read &&
        (in_ch_d == 0);


    // ========================================================
    // 4-MAC ACCUMULATOR
    // ========================================================

    wire signed [ACC_W-1:0] accumulator;

    pw1_mac_4mac #(
        .DATA_W(DATA_W),
        .ACC_W(ACC_W)
    )
    u_mac (
        .clk(clk),
        .reset(reset),

        .activation0(input_rd_data0),
        .activation1(input_rd_data1),
        .activation2(input_rd_data2),
        .activation3(input_rd_data3),

        .weight0(weight_rd_data0),
        .weight1(weight_rd_data1),
        .weight2(weight_rd_data2),
        .weight3(weight_rd_data3),

        .bias(bias_rd_data),

        // First input-channel group initializes
        // accumulator using bias.
        .clear_acc(
            accum_valid &&
            accum_first
        ),

        // Remaining input-channel groups accumulate.
        .enable_acc(
            accum_valid &&
            !accum_first
        ),

        .accumulator(accumulator)
    );


    // ========================================================
    // FINAL OUTPUT ADDRESS
    //
    // accum_out_ch and accum_pixel_idx are already delayed
    // by the controller so that they correspond to the
    // accumulation transaction.
    //
    // Layout:
    //
    //     output_addr =
    //         out_ch * PIXELS +
    //         pixel_idx
    //
    // For 32x32:
    //
    //     channel 0 : 0    ... 31
    //                         ...
    //                         63
    //     channel 1 : 64   ... 127
    //     ...
    //     channel 63: 4032 ... 4095
    // ========================================================

    wire [15:0] accum_output_addr;

    assign accum_output_addr =
        accum_out_ch * PIXELS +
        accum_pixel_idx;


    // ========================================================
    // QUANTIZER VALID PIPELINE
    // ========================================================

    reg quantizer_valid_d;

    reg [15:0] final_output_addr;


    always @(posedge clk) begin

        if (reset) begin

            quantizer_valid_d <= 1'b0;

            final_output_addr <= 16'd0;

        end
        else begin

            // ------------------------------------------------
            // Final accumulation enters quantizer pipeline.
            // ------------------------------------------------

            quantizer_valid_d <=
                accum_valid &&
                accum_last;


            // ------------------------------------------------
            // Capture address belonging to the final
            // accumulation.
            // ------------------------------------------------

            if (accum_valid && accum_last) begin

                final_output_addr <= accum_output_addr;

            end

        end

    end


    // ========================================================
    // QUANTIZER
    // ========================================================

    wire signed [DATA_W-1:0] quantized_data;

    wire quantized_valid;

    pw1_quantizer #(
        .ACC_W(ACC_W),
        .DATA_W(DATA_W),
        .M_FIXED(M_FIXED),
        .SHIFT(SHIFT)
    )
    u_q (
        .accumulator(accumulator),

        .valid_in(quantizer_valid_d),

        .output_data(quantized_data),

        .valid_out(quantized_valid)
    );


    // ========================================================
    // OUTPUT
    // ========================================================

    assign output_data = quantized_data;

    assign output_wr_en = quantized_valid;

    assign output_addr = final_output_addr;


endmodule