`timescale 1ns/1ps
// ============================================================
// STEM ADDRESS GENERATOR - 4 parallel MAC lanes
//
// Operation index:
//   op = ky*9 + kx*3 + cin
//
// Four lanes process op = mac_idx + lane.
// Lane 3 is invalid in the final group (24..26).
// ============================================================
module stem_address_gen #(
    parameter IMG_W = 32,
    parameter CIN   = 3,
    parameter COUT  = 64
)(
    input wire [5:0] out_x,
    input wire [5:0] out_y,
    input wire [5:0] out_ch,
    input wire [4:0] mac_idx,

    input wire bias_request,
    input wire mac_request,
    input wire write_request,

    output reg [11:0] image_rd_addr0,
    output reg [11:0] image_rd_addr1,
    output reg [11:0] image_rd_addr2,
    output reg [11:0] image_rd_addr3,
    output reg image_rd_en0,
    output reg image_rd_en1,
    output reg image_rd_en2,
    output reg image_rd_en3,

    output reg [10:0] weight_rd_addr0,
    output reg [10:0] weight_rd_addr1,
    output reg [10:0] weight_rd_addr2,
    output reg [10:0] weight_rd_addr3,
    output reg weight_rd_en0,
    output reg weight_rd_en1,
    output reg weight_rd_en2,
    output reg weight_rd_en3,

    output reg [5:0] bias_rd_addr,
    output reg bias_rd_en,

    output reg [15:0] output_wr_addr,
    output reg output_wr_en,

    output reg pixel_valid0,
    output reg pixel_valid1,
    output reg pixel_valid2,
    output reg pixel_valid3
);

    integer lane, op, cin_i, kx_i, ky_i;
    integer ix, iy, img_addr, wt_addr, out_addr, pixel_index;

    always @(*) begin
        image_rd_addr0 = 0; image_rd_addr1 = 0;
        image_rd_addr2 = 0; image_rd_addr3 = 0;
        image_rd_en0 = 0; image_rd_en1 = 0;
        image_rd_en2 = 0; image_rd_en3 = 0;

        weight_rd_addr0 = 0; weight_rd_addr1 = 0;
        weight_rd_addr2 = 0; weight_rd_addr3 = 0;
        weight_rd_en0 = 0; weight_rd_en1 = 0;
        weight_rd_en2 = 0; weight_rd_en3 = 0;

        bias_rd_addr = out_ch;
        bias_rd_en = bias_request;

        output_wr_addr = 0;
        output_wr_en = write_request;

        pixel_valid0 = 0; pixel_valid1 = 0;
        pixel_valid2 = 0; pixel_valid3 = 0;

        pixel_index = (out_y * IMG_W) + out_x;
        out_addr = (out_ch * IMG_W * IMG_W) + pixel_index;
        output_wr_addr = out_addr[15:0];

        if (mac_request) begin
            for (lane = 0; lane < 4; lane = lane + 1) begin
                op = mac_idx + lane;

                // Only operations 0..26 are valid.
                if (op < 27) begin
                    ky_i  = op / 9;
                    kx_i  = (op % 9) / 3;
                    cin_i = op % 3;

                    ix = out_x + kx_i - 1;
                    iy = out_y + ky_i - 1;

                    wt_addr = (((out_ch * CIN + cin_i) * 3 + ky_i) * 3) + kx_i;

                    if (lane == 0) begin
                        weight_rd_addr0 = wt_addr[10:0];
                        weight_rd_en0 = 1;
                    end else if (lane == 1) begin
                        weight_rd_addr1 = wt_addr[10:0];
                        weight_rd_en1 = 1;
                    end else if (lane == 2) begin
                        weight_rd_addr2 = wt_addr[10:0];
                        weight_rd_en2 = 1;
                    end else begin
                        weight_rd_addr3 = wt_addr[10:0];
                        weight_rd_en3 = 1;
                    end

                    if ((ix >= 0) && (ix < IMG_W) &&
                        (iy >= 0) && (iy < IMG_W)) begin
                        img_addr = ((iy * IMG_W) + ix) * CIN + cin_i;

                        if (lane == 0) begin
                            image_rd_addr0 = img_addr[11:0];
                            image_rd_en0 = 1;
                            pixel_valid0 = 1;
                        end else if (lane == 1) begin
                            image_rd_addr1 = img_addr[11:0];
                            image_rd_en1 = 1;
                            pixel_valid1 = 1;
                        end else if (lane == 2) begin
                            image_rd_addr2 = img_addr[11:0];
                            image_rd_en2 = 1;
                            pixel_valid2 = 1;
                        end else begin
                            image_rd_addr3 = img_addr[11:0];
                            image_rd_en3 = 1;
                            pixel_valid3 = 1;
                        end
                    end
                end
            end
        end
    end
endmodule
