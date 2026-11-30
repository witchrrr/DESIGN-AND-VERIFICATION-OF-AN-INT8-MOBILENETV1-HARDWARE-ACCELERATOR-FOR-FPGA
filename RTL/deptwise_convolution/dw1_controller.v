`timescale 1ns/1ps

module dw1_controller #(
    parameter IMG_W=32, parameter OUT_W=32, parameter CHANNELS=64,
    parameter STRIDE=1, parameter DEBUG_ONE_PIXEL=1, parameter DEBUG_CH=0
)(
    input wire clk,input wire reset,input wire start,input wire [3:0] address_pixel_valid,
    output reg busy,output reg done,
    output reg [15:0] out_x,output reg [15:0] out_y,output reg [15:0] out_ch,
    output reg [2:0] mac_group,
    output reg [3:0] pixel_valid,
    output wire bias_request,output wire mac_request,output wire mac_enable,
    output wire mac_final,output wire bias_load,output wire requant_enable,
    output wire write_request
);
    localparam S_IDLE=4'd0,S_BIAS_REQ=4'd1,S_BIAS_WAIT=4'd2,S_BIAS_USE=4'd3,
               S_MAC_REQ=4'd4,S_MAC_WAIT=4'd5,S_MAC=4'd6,S_REQUANT=4'd7,
               S_WRITE=4'd8,S_NEXT=4'd9,S_DONE=4'd10;
    reg [3:0] state;

    assign bias_request=(state==S_BIAS_REQ);
    assign mac_request=(state==S_MAC_REQ);
    assign mac_enable=(state==S_MAC);
    assign mac_final=(state==S_MAC)&&(mac_group==3'd2);
    assign bias_load=(state==S_BIAS_USE);
    assign requant_enable=(state==S_REQUANT);
    assign write_request=(state==S_WRITE);

    always @(posedge clk) begin
        if(reset) begin
            state<=S_IDLE; busy<=0; done<=0;
            out_x<=0; out_y<=0; out_ch<=0; mac_group<=0; pixel_valid<=0;
        end else begin
            done<=0;
            case(state)
                S_IDLE: begin
                    busy<=0;
                    if(start) begin
                        busy<=1; out_x<=0; out_y<=0; out_ch<=0;
                        mac_group<=0; pixel_valid<=0; state<=S_BIAS_REQ;
                    end
                end
                S_BIAS_REQ: state<=S_BIAS_WAIT;
                S_BIAS_WAIT: state<=S_BIAS_USE;
                S_BIAS_USE: begin mac_group<=0; state<=S_MAC_REQ; end
                S_MAC_REQ: begin pixel_valid<= address_pixel_valid; state<=S_MAC_WAIT; end
                S_MAC_WAIT: state<=S_MAC;
                S_MAC: begin
                    if(mac_group==3'd2) state<=S_REQUANT;
                    else begin mac_group<=mac_group+1'b1; state<=S_MAC_REQ; end
                end
                S_REQUANT: state<=S_WRITE;
                S_WRITE: state<=S_NEXT;
                S_NEXT: begin
                    if(DEBUG_ONE_PIXEL) begin
                        if(out_ch < CHANNELS-1) begin out_ch<=out_ch+1'b1; out_x<=0; out_y<=0; state<=S_BIAS_REQ; end
                        else state<=S_DONE;
                    end else if(out_x < OUT_W-1) begin out_x<=out_x+1'b1; state<=S_BIAS_REQ;
                    end else if(out_y < OUT_W-1) begin out_x<=0; out_y<=out_y+1'b1; state<=S_BIAS_REQ;
                    end else if(out_ch < CHANNELS-1) begin out_x<=0; out_y<=0; out_ch<=out_ch+1'b1; state<=S_BIAS_REQ;
                    end else state<=S_DONE;
                end
                S_DONE: begin busy<=0; done<=1; state<=S_IDLE; end
                default: state<=S_IDLE;
            endcase
        end
    end
endmodule
