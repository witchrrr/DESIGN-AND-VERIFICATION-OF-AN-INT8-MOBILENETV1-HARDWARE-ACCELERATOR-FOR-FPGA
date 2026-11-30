`timescale 1ns/1ps
module dw1_engine_core #(
    parameter DATA_W=8,parameter ACC_W=32,parameter IMG_W=32,parameter OUT_W=32,
    parameter CHANNELS=64,parameter STRIDE=1,parameter M_FIXED=32'd2094241263,
    parameter SHIFT=37,parameter DEBUG_ONE_PIXEL=1,parameter DEBUG_CH=0
)(
    input wire clk,input wire reset,input wire start,output wire busy,output wire done,
    output wire [15:0] input_addr0,input_addr1,input_addr2,input_addr3,
    output wire input_rd_en0,input_rd_en1,input_rd_en2,input_rd_en3,
    input wire signed [DATA_W-1:0] input_rd_data0,input_rd_data1,input_rd_data2,input_rd_data3,
    output wire [11:0] weight_addr0,weight_addr1,weight_addr2,weight_addr3,
    output wire weight_rd_en0,weight_rd_en1,weight_rd_en2,weight_rd_en3,
    input wire signed [DATA_W-1:0] weight_rd_data0,weight_rd_data1,weight_rd_data2,weight_rd_data3,
    output wire [7:0] bias_addr,output wire bias_rd_en,input wire signed [ACC_W-1:0] bias_rd_data,
    output wire [15:0] output_addr,output wire output_wr_en,output wire signed [DATA_W-1:0] output_wr_data
);
    wire [15:0] out_x,out_y,out_ch; wire [2:0] mac_group; wire [3:0] address_pixel_valid,pixel_valid;
    wire bias_request,mac_request,mac_enable,mac_final,bias_load,requant_enable,write_request;
    wire signed [ACC_W-1:0] final_accumulator; wire signed [DATA_W-1:0] quantized_data;

    dw1_controller #(.IMG_W(IMG_W),.OUT_W(OUT_W),.CHANNELS(CHANNELS),.STRIDE(STRIDE),.DEBUG_ONE_PIXEL(DEBUG_ONE_PIXEL),.DEBUG_CH(DEBUG_CH)) u_controller(
        .clk(clk),.reset(reset),.start(start),.address_pixel_valid(address_pixel_valid),.busy(busy),.done(done),
        .out_x(out_x),.out_y(out_y),.out_ch(out_ch),.mac_group(mac_group),.pixel_valid(pixel_valid),
        .bias_request(bias_request),.mac_request(mac_request),.mac_enable(mac_enable),.mac_final(mac_final),
        .bias_load(bias_load),.requant_enable(requant_enable),.write_request(write_request));

    dw1_address_gen #(.IMG_W(IMG_W),.OUT_W(OUT_W),.STRIDE(STRIDE)) u_address_gen(
        .out_x(out_x),.out_y(out_y),.out_ch(out_ch),.mac_group(mac_group),.bias_request(bias_request),.mac_request(mac_request),.write_request(write_request),
        .input_addr0(input_addr0),.input_addr1(input_addr1),.input_addr2(input_addr2),.input_addr3(input_addr3),
        .input_rd_en0(input_rd_en0),.input_rd_en1(input_rd_en1),.input_rd_en2(input_rd_en2),.input_rd_en3(input_rd_en3),
        .weight_addr0(weight_addr0),.weight_addr1(weight_addr1),.weight_addr2(weight_addr2),.weight_addr3(weight_addr3),
        .weight_rd_en0(weight_rd_en0),.weight_rd_en1(weight_rd_en1),.weight_rd_en2(weight_rd_en2),.weight_rd_en3(weight_rd_en3),
        .bias_addr(bias_addr),.bias_rd_en(bias_rd_en),.output_addr(output_addr),.output_wr_en(output_wr_en),.address_pixel_valid(address_pixel_valid));

    dw1_mac #(.DATA_W(DATA_W),.ACC_W(ACC_W)) u_mac(
        .clk(clk),.reset(reset),.bias_load(bias_load),.bias_rd_data(bias_rd_data),.mac_enable(mac_enable),.mac_final(mac_final),.pixel_valid(pixel_valid),
        .input_rd_data0(input_rd_data0),.input_rd_data1(input_rd_data1),.input_rd_data2(input_rd_data2),.input_rd_data3(input_rd_data3),
        .weight_rd_data0(weight_rd_data0),.weight_rd_data1(weight_rd_data1),.weight_rd_data2(weight_rd_data2),.weight_rd_data3(weight_rd_data3),
        .accumulator0(),.accumulator1(),.accumulator2(),.accumulator3(),.final_accumulator(final_accumulator));

    dw1_quantizer #(.DATA_W(DATA_W),.ACC_W(ACC_W),.M_FIXED(M_FIXED),.SHIFT(SHIFT)) u_quantizer(
        .clk(clk),.reset(reset),.requant_enable(requant_enable),.final_accumulator(final_accumulator),.output_data(quantized_data),.requant_value());
    assign output_wr_data=quantized_data;
endmodule
