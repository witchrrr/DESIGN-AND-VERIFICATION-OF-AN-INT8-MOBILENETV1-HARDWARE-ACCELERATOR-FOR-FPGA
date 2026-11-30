`timescale 1ns/1ps
// ============================================================
// FULLY CONNECTED (final classification layer)
// logit[oc] = bias[oc] + sum_ic( gap_feature[ic] * weight[oc][ic] )
// Requantized but NOT ReLU'd -- this is the final logit layer;
// argmax happens outside (or off-chip).
// input_data is the GAP feature bank: INT32 (pre-quantized average),
// weight is INT8, bias is INT32. gap features are re-quantized to
// INT8 range implicitly via the requant scale before use here --
// if your GAP output is already INT8-range, adjust WEIGHT/INPUT
// widths and M_FIXED/SHIFT to match your actual calibration.
// ============================================================
module fc #(
    parameter DATA_W = 8,
    parameter ACC_W = 32,
    parameter IN_FEATURES = 256,
    parameter OUT_CLASSES = 10,
    parameter signed [31:0] M_FIXED = 32'sd1,
    parameter SHIFT = 0
)(
    input wire clk, input wire reset, input wire start,
    output reg [15:0] input_addr, output reg input_rd_en,
    input wire signed [ACC_W-1:0] input_data,
    output reg [15:0] weight_addr, output reg weight_rd_en,
    input wire signed [DATA_W-1:0] weight_data,
    output reg [3:0] bias_addr, output reg bias_rd_en,
    input wire signed [ACC_W-1:0] bias_data,
    output reg [3:0] output_addr, output reg signed [ACC_W-1:0] output_data,
    output reg output_valid,
    output reg busy, output reg done
);
localparam S_IDLE  = 4'd0,
           S_BREQ  = 4'd1,
           S_BWAIT = 4'd2,
           S_BUSE  = 4'd3,
           S_REQ   = 4'd4,
           S_WAIT  = 4'd5,
           S_MAC   = 4'd6,
           S_WRITE = 4'd7,
           S_NEXT  = 4'd8,
           S_DONE  = 4'd9;
           
    reg [3:0] state;
    reg [3:0] oc;
    reg [8:0] ic;
    reg signed [ACC_W-1:0] accumulator;
    reg signed [63:0] requant_temp;

    always @(*) begin
        input_addr = ic[7:0];
        input_rd_en = (state==S_REQ);
        weight_addr = oc*IN_FEATURES + ic;
        weight_rd_en = (state==S_REQ);
        bias_addr = oc;
        bias_rd_en = (state==S_BREQ);
    end

    always @(posedge clk) begin
        if (reset) begin
            state<=S_IDLE; oc<=0; ic<=0; accumulator<=0;
            output_addr<=0; output_data<=0; output_valid<=0;
            busy<=0; done<=0;
        end else begin
            output_valid<=0; done<=0;
            case(state)
                S_IDLE: begin
                    busy<=0;
                    if(start) begin busy<=1; oc<=0; state<=S_BREQ; end
                end
                S_BREQ: state<=S_BWAIT;
                S_BWAIT: state<=S_BUSE;
                S_BUSE: begin accumulator<=bias_data; ic<=0; state<=S_REQ; end
                S_REQ: state<=S_WAIT;
                S_WAIT: state<=S_MAC;
                S_MAC: begin
                    accumulator <= accumulator +
                        ($signed(input_data) * $signed(weight_data));
                    if (ic==IN_FEATURES-1) state<=S_WRITE;
                    else begin ic<=ic+1'b1; state<=S_REQ; end
                end
                S_WRITE: begin
                    // Registered-accumulator hazard: the MAC above just
                    // scheduled accumulator's LAST update via NBA, so
                    // wait one more cycle before requantizing it.
                    state<=S_NEXT;
                end
                S_NEXT: begin
                    requant_temp = ($signed(accumulator) * $signed(M_FIXED));
                    if (SHIFT>0) requant_temp = requant_temp >>> SHIFT;
                    output_addr<=oc;
                    output_data<=requant_temp[ACC_W-1:0];
                    output_valid<=1;
                    if (oc==OUT_CLASSES-1) state<=S_DONE;
                    else begin oc<=oc+1'b1; state<=S_BREQ; end
                end
                S_DONE: begin busy<=0; done<=1; state<=S_IDLE; end
                default: state<=S_IDLE;
            endcase
        end
    end
endmodule
