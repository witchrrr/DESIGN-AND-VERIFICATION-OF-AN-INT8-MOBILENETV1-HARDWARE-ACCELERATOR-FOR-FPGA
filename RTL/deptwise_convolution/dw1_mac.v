`timescale 1ns/1ps
// ============================================================
// DW1 - 4 MAC / CYCLE MAC ACCUMULATOR
// 9 taps are evaluated as 4 + 4 + 1 taps.
// Lane 0 loads the bias; lanes 1..3 start from zero.
// ============================================================
module dw1_mac #(
    parameter DATA_W=8,
    parameter ACC_W=32
)(
    input wire clk,
    input wire reset,
    input wire bias_load,
    input wire signed [ACC_W-1:0] bias_rd_data,
    input wire mac_enable,
    input wire mac_final,
    input wire [3:0] pixel_valid,
    input wire signed [DATA_W-1:0] input_rd_data0,
    input wire signed [DATA_W-1:0] input_rd_data1,
    input wire signed [DATA_W-1:0] input_rd_data2,
    input wire signed [DATA_W-1:0] input_rd_data3,
    input wire signed [DATA_W-1:0] weight_rd_data0,
    input wire signed [DATA_W-1:0] weight_rd_data1,
    input wire signed [DATA_W-1:0] weight_rd_data2,
    input wire signed [DATA_W-1:0] weight_rd_data3,
    output reg signed [ACC_W-1:0] accumulator0,
    output reg signed [ACC_W-1:0] accumulator1,
    output reg signed [ACC_W-1:0] accumulator2,
    output reg signed [ACC_W-1:0] accumulator3,
    output reg signed [ACC_W-1:0] final_accumulator
);
    reg signed [(2*DATA_W)-1:0] p0,p1,p2,p3;
    reg signed [ACC_W-1:0] e0,e1,e2,e3;
    reg signed [ACC_W-1:0] x0,x1,x2,x3;
    reg signed [ACC_W-1:0] n0,n1,n2,n3;
    reg signed [ACC_W-1:0] final_sum;

    always @(posedge clk) begin
        if (reset) begin
            accumulator0 <= 0; accumulator1 <= 0; accumulator2 <= 0; accumulator3 <= 0;
            final_accumulator <= 0;
            p0<=0; p1<=0; p2<=0; p3<=0;
            e0<=0; e1<=0; e2<=0; e3<=0;
            x0<=0; x1<=0; x2<=0; x3<=0;
            n0<=0; n1<=0; n2<=0; n3<=0;
            final_sum<=0;
        end else begin
            if (bias_load) begin
                accumulator0 <= bias_rd_data;
                accumulator1 <= 0;
                accumulator2 <= 0;
                accumulator3 <= 0;
            end

            if (mac_enable) begin
                p0 = (pixel_valid[0] ? input_rd_data0 : 0) * weight_rd_data0;
                p1 = (pixel_valid[1] ? input_rd_data1 : 0) * weight_rd_data1;
                p2 = (pixel_valid[2] ? input_rd_data2 : 0) * weight_rd_data2;
                p3 = (pixel_valid[3] ? input_rd_data3 : 0) * weight_rd_data3;

                e0 = {{(ACC_W-(2*DATA_W)){p0[(2*DATA_W)-1]}},p0};
                e1 = {{(ACC_W-(2*DATA_W)){p1[(2*DATA_W)-1]}},p1};
                e2 = {{(ACC_W-(2*DATA_W)){p2[(2*DATA_W)-1]}},p2};
                e3 = {{(ACC_W-(2*DATA_W)){p3[(2*DATA_W)-1]}},p3};

                n0 = accumulator0 + e0;
                n1 = accumulator1 + e1;
                n2 = accumulator2 + e2;
                n3 = accumulator3 + e3;

                accumulator0 <= n0;
                accumulator1 <= n1;
                accumulator2 <= n2;
                accumulator3 <= n3;

                if (mac_final) begin
                    final_sum = n0 + n1 + n2 + n3;
                    final_accumulator <= final_sum;
                end
            end
        end
    end
endmodule
