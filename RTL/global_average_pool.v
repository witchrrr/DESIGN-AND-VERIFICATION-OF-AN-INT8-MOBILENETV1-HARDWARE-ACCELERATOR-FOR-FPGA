`timescale 1ns/1ps
// ============================================================
// GLOBAL AVERAGE POOL
// Sums PIXELS activations per channel, then divides by PIXELS
// (implemented as an arithmetic right shift -- PIXELS must be
// a power of 2, e.g. 64 for an 8x8 feature map).
// ============================================================
module global_average_pool #(
    parameter DATA_W = 8,
    parameter ACC_W = 32,
    parameter CHANNELS = 256,
    parameter PIXELS = 64
)(
    input wire clk, input wire reset, input wire start,
    output reg [15:0] input_addr, output reg input_rd_en,
    input wire signed [DATA_W-1:0] input_rd_data,
    output reg [7:0] output_addr, output reg signed [ACC_W-1:0] output_data,
    output reg output_valid,
    output reg busy, output reg done
);
    localparam integer SHIFT = $clog2(PIXELS);
    localparam S_IDLE=3'd0, S_ISSUE=3'd1, S_WAIT=3'd2, S_ACCUM=3'd3,
               S_WRITE=3'd4, S_DONE=3'd5;
    reg [2:0] state;
    reg [7:0] ch;
    reg [5:0] pix;
    reg signed [ACC_W-1:0] sum;

    always @(*) begin
        input_addr = ch*PIXELS + pix;
        input_rd_en = (state==S_ISSUE);
    end

    always @(posedge clk) begin
        if (reset) begin
            state<=S_IDLE; ch<=0; pix<=0; sum<=0;
            output_addr<=0; output_data<=0; output_valid<=0;
            busy<=0; done<=0;
        end else begin
            output_valid<=0; done<=0;
            case(state)
                S_IDLE: begin
                    busy<=0;
                    if(start) begin busy<=1; ch<=0; pix<=0; sum<=0; state<=S_ISSUE; end
                end
                S_ISSUE: state<=S_WAIT;
                S_WAIT: state<=S_ACCUM;
                S_ACCUM: begin
                    sum <= sum + {{(ACC_W-DATA_W){input_rd_data[DATA_W-1]}}, input_rd_data};
                    if (pix==PIXELS-1) state<=S_WRITE;
                    else begin pix<=pix+1'b1; state<=S_ISSUE; end
                end
                S_WRITE: begin
                    output_addr<=ch;
                    // Round-to-nearest before the shift (matches the
                    // convention used elsewhere in the pipeline).
                    output_data<= (sum + (1<<(SHIFT-1))) >>> SHIFT;
                    output_valid<=1;
                    if (ch==CHANNELS-1) state<=S_DONE;
                    else begin ch<=ch+1'b1; pix<=0; sum<=0; state<=S_ISSUE; end
                end
                S_DONE: begin busy<=0; done<=1; state<=S_IDLE; end
                default: state<=S_IDLE;
            endcase
        end
    end
endmodule
