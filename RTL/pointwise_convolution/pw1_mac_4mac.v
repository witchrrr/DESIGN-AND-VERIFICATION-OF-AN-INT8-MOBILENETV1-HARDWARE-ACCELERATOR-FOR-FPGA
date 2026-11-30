`timescale 1ns/1ps

// ============================================================
// POINTWISE 4-MAC ACCUMULATOR
// Four input-channel products are accumulated per cycle.
// On the first group: accumulator = bias + p0+p1+p2+p3.
// ============================================================
module pw1_mac_4mac #(
    parameter DATA_W = 8,
    parameter ACC_W  = 32
)(
    input wire clk,
    input wire reset,

    input wire signed [DATA_W-1:0] activation0,
    input wire signed [DATA_W-1:0] activation1,
    input wire signed [DATA_W-1:0] activation2,
    input wire signed [DATA_W-1:0] activation3,

    input wire signed [DATA_W-1:0] weight0,
    input wire signed [DATA_W-1:0] weight1,
    input wire signed [DATA_W-1:0] weight2,
    input wire signed [DATA_W-1:0] weight3,

    input wire signed [ACC_W-1:0] bias,
    input wire clear_acc,
    input wire enable_acc,

    output reg signed [ACC_W-1:0] accumulator
);
    wire signed [(2*DATA_W)-1:0] p0 = activation0 * weight0;
    wire signed [(2*DATA_W)-1:0] p1 = activation1 * weight1;
    wire signed [(2*DATA_W)-1:0] p2 = activation2 * weight2;
    wire signed [(2*DATA_W)-1:0] p3 = activation3 * weight3;

    wire signed [ACC_W-1:0] e0 = {{(ACC_W-(2*DATA_W)){p0[(2*DATA_W)-1]}},p0};
    wire signed [ACC_W-1:0] e1 = {{(ACC_W-(2*DATA_W)){p1[(2*DATA_W)-1]}},p1};
    wire signed [ACC_W-1:0] e2 = {{(ACC_W-(2*DATA_W)){p2[(2*DATA_W)-1]}},p2};
    wire signed [ACC_W-1:0] e3 = {{(ACC_W-(2*DATA_W)){p3[(2*DATA_W)-1]}},p3};
    wire signed [ACC_W-1:0] sum4 = e0 + e1 + e2 + e3;

    always @(posedge clk) begin
        if (reset)
            accumulator <= {ACC_W{1'b0}};
        else if (clear_acc)
            accumulator <= bias + sum4;
        else if (enable_acc)
            accumulator <= accumulator + sum4;
    end
endmodule
