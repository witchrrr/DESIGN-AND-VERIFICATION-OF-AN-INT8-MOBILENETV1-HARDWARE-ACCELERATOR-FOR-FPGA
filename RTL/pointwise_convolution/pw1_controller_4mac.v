`timescale 1ns/1ps

// ============================================================
// POINTWISE 4-MAC CONTROLLER
//
// Synchronous-memory pipeline:
//
//   Cycle N:
//       issue READ request
//
//   Cycle N+1:
//       memory returns READ data
//
//   Cycle N+1 -> N+2:
//       ACCUM uses the returned data
//
// The request metadata is pipelined together with the memory
// request so that output-channel/pixel coordinates remain aligned.
// ============================================================

module pw1_controller_4mac #(
    parameter IN_CHANNELS      = 64,
    parameter OUT_CHANNELS     = 64,
    parameter PIXELS           = 1024,
    parameter DEBUG_ONE_PIXEL  = 0
)(
    input wire clk,
    input wire reset,
    input wire start,

    // --------------------------------------------------------
    // Memory request
    // --------------------------------------------------------
    output reg issue_read,

    // --------------------------------------------------------
    // MAC control
    // --------------------------------------------------------
    output reg accum_valid,
    output reg accum_first,
    output reg accum_last,

    // --------------------------------------------------------
    // Current READ request coordinates
    // --------------------------------------------------------
    output reg [7:0]  in_ch,
    output reg [7:0]  out_ch,
    output reg [9:0]  pixel_idx,

    // --------------------------------------------------------
    // Coordinates belonging to ACCUM transaction
    // --------------------------------------------------------
    output reg [7:0]  accum_out_ch,
    output reg [9:0]  accum_pixel_idx,

    // --------------------------------------------------------
    // Coordinates belonging to the READ that was actually
    // issued (issue_read is registered, one cycle behind the
    // controller's decision -- in_ch/out_ch/pixel_idx above
    // have already advanced to the NEXT group by the time
    // issue_read goes high, so the address generator must NOT
    // use them directly). in_ch_d/out_ch_d/pixel_idx_d are
    // captured at the same cycle as issue_d/first_d/last_d
    // (i.e. BEFORE the advance), so they correctly describe
    // whichever group issue_read is actually requesting.
    // --------------------------------------------------------
    output reg [7:0]  in_ch_d,
    output reg [7:0]  out_ch_d,
    output reg [9:0]  pixel_idx_d,

    // --------------------------------------------------------
    // Status
    // --------------------------------------------------------
    output reg busy,
    output reg done
);

    localparam integer RUN_PIXELS =
        DEBUG_ONE_PIXEL ? 1 : PIXELS;

    localparam S_IDLE  = 2'd0;
    localparam S_RUN   = 2'd1;
    localparam S_FLUSH = 2'd2;
    localparam S_DONE  = 2'd3;

    reg [1:0] state;

    // ============================================================
    // READ -> ACCUM PIPELINE
    //
    // issue_d contains the READ request from the previous
    // controller cycle.
    //
    // Because the activation/weight memories are synchronous,
    // the returned data is available during the cycle in which
    // accum_valid is asserted.
    // ============================================================

    reg        issue_d;
    reg        first_d;
    reg        last_d;

    // ============================================================
    // MAIN CONTROLLER
    // ============================================================

   always @(posedge clk) begin

    if (reset) begin

        state <= S_IDLE;

        busy <= 1'b0;
        done <= 1'b0;

        issue_read <= 1'b0;

        // ----------------------------------------------------
        // Reset ACCUM pipeline outputs
        // ----------------------------------------------------
        accum_valid <= 1'b0;
        accum_first <= 1'b0;
        accum_last  <= 1'b0;

        in_ch     <= 8'd0;
        out_ch    <= 8'd0;
        pixel_idx <= 10'd0;

        accum_out_ch    <= 8'd0;
        accum_pixel_idx <= 10'd0;

        issue_d <= 1'b0;
        first_d <= 1'b0;
        last_d  <= 1'b0;

        out_ch_d    <= 8'd0;
        pixel_idx_d <= 10'd0;
        in_ch_d     <= 8'd0;

    end
    else begin

        // ----------------------------------------------------
        // Default status
        // ----------------------------------------------------

        done <= 1'b0;

        // ----------------------------------------------------
        // Default request/control values
        // ----------------------------------------------------

        issue_read <= 1'b0;

        // ----------------------------------------------------
        // READ -> ACCUM pipeline
        //
        // The synchronous memories return the data associated
        // with the previous READ request.
        // ----------------------------------------------------

        accum_valid <= issue_d;
        accum_first <= first_d;
        accum_last  <= last_d;

        accum_out_ch    <= out_ch_d;
        accum_pixel_idx <= pixel_idx_d;

        // ----------------------------------------------------
        // Clear request pipeline by default.
        //
        // S_RUN creates the next transaction when required.
        // ----------------------------------------------------

        issue_d <= 1'b0;
        first_d <= 1'b0;
        last_d  <= 1'b0;

        // ----------------------------------------------------
        // STATE MACHINE
        // ----------------------------------------------------


            // ====================================================
            // STATE MACHINE
            // ====================================================

            case (state)

                // ------------------------------------------------
                // IDLE
                // ------------------------------------------------

                S_IDLE: begin

                    busy <= 1'b0;

                    if (start) begin

                        busy <= 1'b1;

                        in_ch     <= 8'd0;
                        out_ch    <= 8'd0;
                        pixel_idx <= 10'd0;

                        state <= S_RUN;

                    end

                end


                // ------------------------------------------------
                // RUN
                //
                // One 4-channel transaction is launched every
                // cycle.
                // ------------------------------------------------

                S_RUN: begin

                    busy <= 1'b1;

                    // --------------------------------------------
                    // Launch READ
                    // --------------------------------------------

                    issue_read <= 1'b1;

                    // Pipeline the fact that a READ was launched.
                    issue_d <= 1'b1;

                    // First group of four input channels.
                    first_d <= (in_ch == 0);

                    // Last group of four input channels.
                    last_d <= (in_ch >= IN_CHANNELS-4);

                    // Save transaction coordinates.
                    //
                    // These coordinates belong to THIS READ and
                    // therefore must travel with its returned data.
                    out_ch_d    <= out_ch;
                    pixel_idx_d <= pixel_idx;
                    in_ch_d     <= in_ch;


                    // --------------------------------------------
                    // Advance input-channel group
                    // --------------------------------------------

                    if (in_ch < IN_CHANNELS-4) begin

                        in_ch <= in_ch + 4;

                    end

                    // --------------------------------------------
                    // Finished all input channels for this pixel
                    // --------------------------------------------

                    else if (pixel_idx < RUN_PIXELS-1) begin

                        in_ch     <= 0;
                        pixel_idx <= pixel_idx + 1;

                    end

                    // --------------------------------------------
                    // Finished all pixels for this output channel
                    // --------------------------------------------

                    else if (out_ch < OUT_CHANNELS-1) begin

                        in_ch     <= 0;
                        pixel_idx <= 0;
                        out_ch    <= out_ch + 1;

                    end

                    // --------------------------------------------
                    // Final READ
                    // --------------------------------------------

                    else begin

                        // The current READ has just been launched.
                        //
                        // Do not launch another READ.
                        //
                        // Enter FLUSH so the final returned memory
                        // data can propagate through the pipeline.

                        state <= S_FLUSH;

                    end

                end


                // ------------------------------------------------
                // FLUSH
                //
                // No new READ.
                //
                // issue_d was cleared above, so after the previous
                // final request has been consumed there is no new
                // accumulation transaction.
                // ------------------------------------------------

                S_FLUSH: begin

                    busy <= 1'b1;

                    issue_read <= 1'b0;

                    issue_d <= 1'b0;
                    first_d <= 1'b0;
                    last_d  <= 1'b0;

                    state <= S_DONE;

                end


                // ------------------------------------------------
                // DONE
                // ------------------------------------------------

                S_DONE: begin

                    busy <= 1'b0;

                    done <= 1'b1;

                    state <= S_IDLE;

                end


                // ------------------------------------------------
                // SAFETY
                // ------------------------------------------------

                default: begin

                    state <= S_IDLE;

                    busy <= 1'b0;
                    done <= 1'b0;

                    issue_read <= 1'b0;

                    issue_d <= 1'b0;

                    accum_valid <= 1'b0;
                    accum_first <= 1'b0;
                    accum_last  <= 1'b0;

                end

            endcase

        end

    end

endmodule