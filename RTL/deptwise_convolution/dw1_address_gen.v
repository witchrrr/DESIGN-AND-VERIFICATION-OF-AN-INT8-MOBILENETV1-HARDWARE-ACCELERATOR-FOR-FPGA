`timescale 1ns/1ps
module dw1_address_gen #(
    parameter IMG_W=32, parameter OUT_W=32, parameter STRIDE=1
)(
    input wire [15:0] out_x, input wire [15:0] out_y, input wire [15:0] out_ch,
    input wire [2:0] mac_group, input wire bias_request, input wire mac_request, input wire write_request,
    output reg [15:0] input_addr0, input_addr1, input_addr2, input_addr3,
    output reg input_rd_en0, input_rd_en1, input_rd_en2, input_rd_en3,
    output reg [11:0] weight_addr0, weight_addr1, weight_addr2, weight_addr3,
    output reg weight_rd_en0, weight_rd_en1, weight_rd_en2, weight_rd_en3,
    output reg [7:0] bias_addr, output reg bias_rd_en,
    output reg [15:0] output_addr, output reg output_wr_en,
    output reg [3:0] address_pixel_valid
);
    integer lane, tap, tx, ty, ix, iy;
    reg [13:0] wt_base;
    integer base_input;

    always @(*) begin
        input_addr0=0; input_addr1=0; input_addr2=0; input_addr3=0;
        input_rd_en0=0; input_rd_en1=0; input_rd_en2=0; input_rd_en3=0;
        weight_addr0=0; weight_addr1=0; weight_addr2=0; weight_addr3=0;
        weight_rd_en0=0; weight_rd_en1=0; weight_rd_en2=0; weight_rd_en3=0;
        bias_addr=0; bias_rd_en=0; output_addr=0; output_wr_en=0; address_pixel_valid=0;

        wt_base = out_ch * 12; // 12 bytes per channel (9 weights + 3 padding bytes)

        if(bias_request) begin 
            bias_addr = out_ch[7:0]; 
            bias_rd_en = 1; 
        end

        if(mac_request) begin
            for(lane=0; lane<4; lane=lane+1) begin
                tap = (mac_group * 4) + lane;
                if(tap < 9) begin
                    ty = tap / 3; 
                    tx = tap - (ty * 3);
                    ix = (out_x * STRIDE) + tx - 1;
                    iy = (out_y * STRIDE) + ty - 1;

                    case(lane)
                        0: weight_addr0 = (wt_base + tap) >> 2;
                        1: weight_addr1 = (wt_base + tap) >> 2;
                        2: weight_addr2 = (wt_base + tap) >> 2;
                        3: weight_addr3 = (wt_base + tap) >> 2;
                    endcase

                    if((ix >= 0) && (ix < IMG_W) && (iy >= 0) && (iy < IMG_W)) begin
                        base_input = (out_ch * IMG_W * IMG_W) + (iy * IMG_W) + ix;
                        case(lane)
                            0: begin input_addr0 = base_input; input_rd_en0 = 1; address_pixel_valid[0] = 1; end
                            1: begin input_addr1 = base_input; input_rd_en1 = 1; address_pixel_valid[1] = 1; end
                            2: begin input_addr2 = base_input; input_rd_en2 = 1; address_pixel_valid[2] = 1; end
                            3: begin input_addr3 = base_input; input_rd_en3 = 1; address_pixel_valid[3] = 1; end
                        endcase
                    end
                    
                    case(lane)
                        0: weight_rd_en0 = 1; 
                        1: weight_rd_en1 = 1; 
                        2: weight_rd_en2 = 1; 
                        3: weight_rd_en3 = 1;
                    endcase
                end
            end
        end

        if(write_request) begin
            output_addr = (out_ch * OUT_W * OUT_W) + (out_y * OUT_W) + out_x;
            output_wr_en = 1;
        end
    end
endmodule