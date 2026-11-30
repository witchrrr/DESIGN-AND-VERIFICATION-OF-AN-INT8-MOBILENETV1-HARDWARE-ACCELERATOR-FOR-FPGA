`timescale 1ns/1ps
// ============================================================
// STEM CONTROLLER - 4 MACs / cycle
//
// One output pixel/channel requires 3x3x3 = 27 MAC operations.
// mac_idx walks through those 27 operations in groups of four:
//   cycle group 0: ops 0..3
//   ...
//   cycle group 6: ops 24..26 (lane 3 is invalid)
//
// The four lanes are independent MAC accumulators.
// ============================================================
module stem_controller #(
    parameter IMG_W = 32,
    parameter CIN = 3,
    parameter COUT = 64,
    // 0 = full 32x32x64 layer (default, same as stem_top)
    // 1 = one pixel, all output channels
    // 2 = one pixel, one output channel
    parameter DEBUG_ONE_PIXEL = 0
)(
    input wire clk,
    input wire reset,
    input wire start,
    output reg busy,
    output reg done,
    output reg [5:0] out_x,
    output reg [5:0] out_y,
    output reg [5:0] out_ch,
    output reg [4:0] mac_idx,
    output wire bias_request,
    output wire mac_request,
    output wire mac_enable,
    output wire mac_final,
    output wire bias_load,
    output wire requant_enable,
    output wire write_request
);
    localparam S_IDLE       = 4'd0;
    localparam S_BIAS_REQ  = 4'd1;
    localparam S_BIAS_WAIT = 4'd2;
    localparam S_BIAS_USE  = 4'd3;
    localparam S_MAC_REQ   = 4'd4;
    localparam S_MAC_WAIT  = 4'd5;
    localparam S_MAC       = 4'd6;
    localparam S_REQUANT   = 4'd7;
    localparam S_WRITE     = 4'd8;
    localparam S_NEXT      = 4'd9;
    localparam S_DONE      = 4'd10;
    reg [3:0] state;

    assign bias_request   = (state == S_BIAS_REQ);
    assign mac_request   = (state == S_MAC_REQ);
    assign mac_enable    = (state == S_MAC);
    assign mac_final     = (state == S_MAC) && (mac_idx >= 5'd24);
    assign bias_load     = (state == S_BIAS_USE);
    assign requant_enable= (state == S_REQUANT);
    assign write_request = (state == S_WRITE);

    always @(posedge clk) begin
        if (reset) begin
            state   <= S_IDLE;
            busy    <= 1'b0;
            done    <= 1'b0;
            out_x   <= 0;
            out_y   <= 0;
            out_ch  <= 0;
            mac_idx <= 0;
        end else begin
            done <= 1'b0;
            case (state)
                S_IDLE: begin
                    busy <= 1'b0;
                    if (start) begin
                        busy    <= 1'b1;
                        out_x   <= 0;
                        out_y   <= 0;
                        out_ch  <= 0;
                        mac_idx <= 0;
                        state   <= S_BIAS_REQ;
                    end
                end

                S_BIAS_REQ:  state <= S_BIAS_WAIT;
                S_BIAS_WAIT: state <= S_BIAS_USE;

                S_BIAS_USE: begin
                    mac_idx <= 0;
                    state   <= S_MAC_REQ;
                end

                S_MAC_REQ:  state <= S_MAC_WAIT;
                S_MAC_WAIT: state <= S_MAC;

                S_MAC: begin
                    if (mac_idx == 5'd24) begin
                        // Final group contains operations 24,25,26.
                        state <= S_REQUANT;
                    end else begin
                        mac_idx <= mac_idx + 5'd4;
                        state   <= S_MAC_REQ;
                    end
                end

                S_REQUANT: state <= S_WRITE;
                S_WRITE:   state <= S_NEXT;

                S_NEXT: begin
                    if (DEBUG_ONE_PIXEL == 2) begin
                        state <= S_DONE;
                    end
                    else if (DEBUG_ONE_PIXEL == 1) begin
                        if (out_ch < COUT-1) begin
                            out_ch  <= out_ch + 1'b1;
                            mac_idx <= 0;
                            state   <= S_BIAS_REQ;
                        end else begin
                            state <= S_DONE;
                        end
                    end
                    else begin
                        if (out_ch < COUT-1) begin
                            out_ch  <= out_ch + 1'b1;
                            mac_idx <= 0;
                            state   <= S_BIAS_REQ;
                        end
                        else if (out_x < IMG_W-1) begin
                            out_x   <= out_x + 1'b1;
                            out_ch  <= 0;
                            mac_idx <= 0;
                            state   <= S_BIAS_REQ;
                        end
                        else if (out_y < IMG_W-1) begin
                            out_y   <= out_y + 1'b1;
                            out_x   <= 0;
                            out_ch  <= 0;
                            mac_idx <= 0;
                            state   <= S_BIAS_REQ;
                        end
                        else begin
                            state <= S_DONE;
                        end
                    end
                end

                S_DONE: begin
                    busy  <= 1'b0;
                    done  <= 1'b1;
                    state <= S_IDLE;
                end

                default: begin
                    state <= S_IDLE;
                    busy  <= 1'b0;
                    done  <= 1'b0;
                end
            endcase
        end
    end
endmodule