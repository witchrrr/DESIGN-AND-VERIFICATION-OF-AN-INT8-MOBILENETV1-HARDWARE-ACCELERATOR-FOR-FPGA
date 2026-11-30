`timescale 1ns/1ps
// ============================================================
// STEM 4-LANE MAC / ACCUMULATOR
//
// Lane 0 receives the bias. Lanes 1..3 start from zero.
// final_accumulator is the sum of all four partial accumulators
// after the current final group has been applied.
// ============================================================
module stem_mac #(
    parameter DATA_W = 8,
    parameter ACC_W  = 32
)(
    input wire clk,
    input wire reset,
    input wire bias_load,
    input wire signed [ACC_W-1:0] bias_data,

    input wire mac_enable,
    input wire mac_final,

    input wire pixel_valid0,
    input wire pixel_valid1,
    input wire pixel_valid2,
    input wire pixel_valid3,

    input wire signed [DATA_W-1:0] pixel_data0,
    input wire signed [DATA_W-1:0] pixel_data1,
    input wire signed [DATA_W-1:0] pixel_data2,
    input wire signed [DATA_W-1:0] pixel_data3,

    input wire signed [DATA_W-1:0] weight_data0,
    input wire signed [DATA_W-1:0] weight_data1,
    input wire signed [DATA_W-1:0] weight_data2,
    input wire signed [DATA_W-1:0] weight_data3,

    output reg signed [ACC_W-1:0] accumulator0,
    output reg signed [ACC_W-1:0] accumulator1,
    output reg signed [ACC_W-1:0] accumulator2,
    output reg signed [ACC_W-1:0] accumulator3,
    output reg signed [ACC_W-1:0] final_accumulator
);

    reg signed [ACC_W-1:0] product0, product1, product2, product3;
    reg signed [ACC_W-1:0] next0, next1, next2, next3;
    reg signed [ACC_W:0] total_next;

    always @(*) begin
        product0 = (pixel_valid0 ? pixel_data0 : 0) * weight_data0;
        product1 = (pixel_valid1 ? pixel_data1 : 0) * weight_data1;
        product2 = (pixel_valid2 ? pixel_data2 : 0) * weight_data2;
        product3 = (pixel_valid3 ? pixel_data3 : 0) * weight_data3;

        next0 = accumulator0 + product0;
        next1 = accumulator1 + product1;
        next2 = accumulator2 + product2;
        next3 = accumulator3 + product3;

        total_next = $signed(next0) + $signed(next1) +
                     $signed(next2) + $signed(next3);
    end

    always @(posedge clk) begin
        if (reset) begin
            accumulator0 <= 0;
            accumulator1 <= 0;
            accumulator2 <= 0;
            accumulator3 <= 0;
            final_accumulator <= 0;
        end else begin
            if (bias_load) begin
                accumulator0 <= bias_data;
                accumulator1 <= 0;
                accumulator2 <= 0;
                accumulator3 <= 0;
            end

            if (mac_enable) begin
                accumulator0 <= next0;
                accumulator1 <= next1;
                accumulator2 <= next2;
                accumulator3 <= next3;

                if (mac_final)
                    final_accumulator <= total_next[ACC_W-1:0];
            end
        end
    end
endmodule
