module mobilenet_top25 #(
    parameter DATA_W = 8,
    parameter ACC_W  = 32,

    parameter INPUT_MEM_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/input/input_image.mem",

    parameter STEM_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/stem_weights.mem",
    parameter STEM_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/stem_bias.mem",

    parameter DW1_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw1_weights.mem",
    parameter DW1_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw1_bias.mem",

    parameter PW1_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw1_weights.mem",
    parameter PW1_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw1_bias.mem",

    parameter DW2_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw2_weights.mem",
    parameter DW2_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw2_bias.mem",

    parameter PW2_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw2_weights.mem",
    parameter PW2_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw2_bias.mem",

    parameter DW3_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw3_weights.mem",
    parameter DW3_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw3_bias.mem",

    parameter PW3_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw3_weights.mem",
    parameter PW3_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw3_bias.mem",

    parameter DW4_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw4_weights.mem",
    parameter DW4_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw4_bias.mem",

    parameter PW4_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw4_weights.mem",
    parameter PW4_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw4_bias.mem",

    parameter DW5_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw5_weights.mem",
    parameter DW5_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw5_bias.mem",

    parameter PW5_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw5_weights.mem",
    parameter PW5_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw5_bias.mem",

    parameter DW6_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw6_weights.mem",
    parameter DW6_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw6_bias.mem",

    parameter PW6_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw6_weights.mem",
    parameter PW6_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw6_bias.mem",

    parameter DW7_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw7_weights.mem",
    parameter DW7_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw7_bias.mem",

    parameter PW7_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw7_weights.mem",
    parameter PW7_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw7_bias.mem",

    parameter FC_WEIGHT_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/fc_weights.mem",
    parameter FC_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/fc_bias.mem",

    // Requantization parameters copied from the verified software map
    // outputs/quantization/requant_map.json. Keep this file separate
    // from the previously FPGA-verified source until this version has
    // passed software-golden and hardware validation.
    parameter signed [31:0] STEM_M_FIXED = 32'sd2146573480,
    parameter integer STEM_SHIFT = 40,

    parameter signed [31:0] DW1_M_FIXED = 32'sd2094241263,
    parameter integer DW1_SHIFT = 37,
    parameter signed [31:0] PW1_M_FIXED = 32'sd1418423653,
    parameter integer PW1_SHIFT = 37,

    parameter signed [31:0] DW2_M_FIXED = 32'sd1215470801,
    parameter integer DW2_SHIFT = 37,
    parameter signed [31:0] PW2_M_FIXED = 32'sd1089868497,
    parameter integer PW2_SHIFT = 37,

    parameter signed [31:0] DW3_M_FIXED = 32'sd1262108326,
    parameter integer DW3_SHIFT = 37,
    parameter signed [31:0] PW3_M_FIXED = 32'sd1325631706,
    parameter integer PW3_SHIFT = 37,

    parameter signed [31:0] DW4_M_FIXED = 32'sd1414335236,
    parameter integer DW4_SHIFT = 38,
    parameter signed [31:0] PW4_M_FIXED = 32'sd1591227496,
    parameter integer PW4_SHIFT = 38,

    parameter signed [31:0] DW5_M_FIXED = 32'sd1764078615,
    parameter integer DW5_SHIFT = 37,
    parameter signed [31:0] PW5_M_FIXED = 32'sd2142519430,
    parameter integer PW5_SHIFT = 39,

    parameter signed [31:0] DW6_M_FIXED = 32'sd1212449872,
    parameter integer DW6_SHIFT = 37,
    parameter signed [31:0] PW6_M_FIXED = 32'sd1251204707,
    parameter integer PW6_SHIFT = 38,

    parameter signed [31:0] DW7_M_FIXED = 32'sd1095078381,
    parameter integer DW7_SHIFT = 37,
    parameter signed [31:0] PW7_M_FIXED = 32'sd1287116750,
    parameter integer PW7_SHIFT = 36,

    // FC compares raw INT32 logits; no FC requantization is performed.
    parameter signed [31:0] FC_M_FIXED = 32'sd1,
    parameter integer FC_SHIFT = 0
)(
    input  wire clk,
    input  wire reset,
    input  wire start,

    // UART image-write handshake: source bus is held stable until ACK.
    input  wire image_wr_req_toggle,
    input  wire [11:0] image_wr_addr,
    input  wire signed [DATA_W-1:0] image_wr_data,
    output reg  image_wr_ack_toggle,

    output wire busy,
    output wire done,

    output wire gap_done,
    output wire [7:0] gap_output_addr,
    output wire signed [ACC_W-1:0] gap_output_data,
    output wire gap_output_valid,

    output wire fc_done,
    output wire [3:0] fc_output_addr,
    output wire signed [ACC_W-1:0] fc_output_data,
    output wire fc_output_valid,

    output reg [3:0] predicted_class
);

    localparam integer ACT_DEPTH = 65536;

    localparam [4:0]
        T_IDLE = 5'd0,
        T_STEM = 5'd1,
        T_DW1  = 5'd2,
        T_PW1  = 5'd3,
        T_DW2  = 5'd4,
        T_PW2  = 5'd5,
        T_DW3  = 5'd6,
        T_PW3  = 5'd7,
        T_DW4  = 5'd8,
        T_PW4  = 5'd9,
        T_DW5  = 5'd10,
        T_PW5  = 5'd11,
        T_DW6  = 5'd12,
        T_PW6  = 5'd13,
        T_DW7  = 5'd14,
        T_PW7  = 5'd15,
        T_GAP  = 5'd16,
        T_FC   = 5'd17,
        T_DONE = 5'd18;

    reg [4:0] state;

    reg stem_start, dw1_start, pw1_start;
    reg dw2_start, pw2_start;
    reg dw3_start, pw3_start;
    reg dw4_start, pw4_start;
    reg dw5_start, pw5_start;
    reg dw6_start, pw6_start;
    reg dw7_start, pw7_start;
    reg gap_start, fc_start;

    wire stem_done, dw1_done, pw1_done;
    wire dw2_done, pw2_done;
    wire dw3_done, pw3_done;
    wire dw4_done, pw4_done;
    wire dw5_done, pw5_done;
    wire dw6_done, pw6_done;
    wire dw7_done, pw7_done;
    wire gap_done_i, fc_done_i;

wire clk_50;

clock_divider u_clk_div (
    .clk    (clk),
    .reset  (reset),
    .clk_50 (clk_50)
);

// Synchronize the UART write request toggle into the 25 MHz domain.
// The 100 MHz controller holds address/data stable until the ACK returns.
(* ASYNC_REG = "TRUE" *) reg image_wr_req_meta = 1'b0;
(* ASYNC_REG = "TRUE" *) reg image_wr_req_sync = 1'b0;

always @(posedge clk_50) begin
    if (reset) begin
        image_wr_req_meta <= 1'b0;
        image_wr_req_sync <= 1'b0;
        image_wr_ack_toggle <= 1'b0;
    end else begin
        image_wr_req_meta <= image_wr_req_toggle;
        image_wr_req_sync <= image_wr_req_meta;
        if (image_wr_req_sync != image_wr_ack_toggle)
            image_wr_ack_toggle <= image_wr_req_sync;
    end
end

wire image_wr_en_25 = (image_wr_req_sync != image_wr_ack_toggle);

// Synchronize the start level into the accelerator clock domain.
(* ASYNC_REG = "TRUE" *) reg start_meta = 1'b0;
(* ASYNC_REG = "TRUE" *) reg start_sync = 1'b0;

always @(posedge clk_50) begin
    if (reset) begin
        start_meta <= 1'b0;
        start_sync <= 1'b0;
    end else begin
        start_meta <= start;
        start_sync <= start_meta;
    end
end

    assign busy = (state != T_IDLE) && (state != T_DONE);
    assign done = (state == T_DONE);

    always @(posedge clk_50) begin
        if (reset) begin
            state <= T_IDLE;
            stem_start <= 1'b0; dw1_start <= 1'b0; pw1_start <= 1'b0;
            dw2_start <= 1'b0; pw2_start <= 1'b0;
            dw3_start <= 1'b0; pw3_start <= 1'b0;
            dw4_start <= 1'b0; pw4_start <= 1'b0;
            dw5_start <= 1'b0; pw5_start <= 1'b0;
            dw6_start <= 1'b0; pw6_start <= 1'b0;
            dw7_start <= 1'b0; pw7_start <= 1'b0;
            gap_start <= 1'b0; fc_start <= 1'b0;
        end else begin
            stem_start <= 1'b0; dw1_start <= 1'b0; pw1_start <= 1'b0;
            dw2_start <= 1'b0; pw2_start <= 1'b0;
            dw3_start <= 1'b0; pw3_start <= 1'b0;
            dw4_start <= 1'b0; pw4_start <= 1'b0;
            dw5_start <= 1'b0; pw5_start <= 1'b0;
            dw6_start <= 1'b0; pw6_start <= 1'b0;
            dw7_start <= 1'b0; pw7_start <= 1'b0;
            gap_start <= 1'b0; fc_start <= 1'b0;

            case (state)
                T_IDLE: if (start_sync) begin stem_start <= 1'b1; state <= T_STEM; end
                T_STEM: if (stem_done) begin dw1_start <= 1'b1; state <= T_DW1; end
                T_DW1:  if (dw1_done)  begin pw1_start <= 1'b1; state <= T_PW1; end
                T_PW1:  if (pw1_done)  begin dw2_start <= 1'b1; state <= T_DW2; end
                T_DW2:  if (dw2_done)  begin pw2_start <= 1'b1; state <= T_PW2; end
                T_PW2:  if (pw2_done)  begin dw3_start <= 1'b1; state <= T_DW3; end
                T_DW3:  if (dw3_done)  begin pw3_start <= 1'b1; state <= T_PW3; end
                T_PW3:  if (pw3_done)  begin dw4_start <= 1'b1; state <= T_DW4; end
                T_DW4:  if (dw4_done)  begin pw4_start <= 1'b1; state <= T_PW4; end
                T_PW4:  if (pw4_done)  begin dw5_start <= 1'b1; state <= T_DW5; end
                T_DW5:  if (dw5_done)  begin pw5_start <= 1'b1; state <= T_PW5; end
                T_PW5:  if (pw5_done)  begin dw6_start <= 1'b1; state <= T_DW6; end
                T_DW6:  if (dw6_done)  begin pw6_start <= 1'b1; state <= T_PW6; end
                T_PW6:  if (pw6_done)  begin dw7_start <= 1'b1; state <= T_DW7; end
                T_DW7:  if (dw7_done)  begin pw7_start <= 1'b1; state <= T_PW7; end
                T_PW7:  if (pw7_done)  begin gap_start <= 1'b1; state <= T_GAP; end
                T_GAP:  if (gap_done_i) begin fc_start <= 1'b1; state <= T_FC; end
                T_FC:   if (fc_done_i) state <= T_DONE;
                T_DONE: state <= T_IDLE;
                default: state <= T_IDLE;
            endcase
        end
    end

    // ------------------------------------------------------------
    // Layer nets
    // ------------------------------------------------------------
    // STEM is the verified 4-MAC version.
    wire [11:0] stem_img_addr0, stem_img_addr1, stem_img_addr2, stem_img_addr3;
    wire stem_img_en0, stem_img_en1, stem_img_en2, stem_img_en3;
    wire signed [DATA_W-1:0] stem_img_data0, stem_img_data1, stem_img_data2, stem_img_data3;

    wire [10:0] stem_w_addr0, stem_w_addr1, stem_w_addr2, stem_w_addr3;
    wire stem_w_en0, stem_w_en1, stem_w_en2, stem_w_en3;
    wire signed [DATA_W-1:0] stem_w_data0, stem_w_data1, stem_w_data2, stem_w_data3;

    wire [5:0] stem_b_addr;
    wire stem_b_en;
    wire signed [ACC_W-1:0] stem_b_data;

    wire [15:0] stem_o_addr;
    wire stem_o_en;
    wire signed [DATA_W-1:0] stem_o_data;

    // DW layers use the same verified single-port dw1_top interface.

    // DW1: verified 4-MAC interface
    wire [15:0] dw1_in_addr0, dw1_in_addr1, dw1_in_addr2, dw1_in_addr3;
    wire dw1_in_en0, dw1_in_en1, dw1_in_en2, dw1_in_en3;
    wire signed [DATA_W-1:0] dw1_in_data0, dw1_in_data1, dw1_in_data2, dw1_in_data3;
    wire [11:0] dw1_w_addr0, dw1_w_addr1, dw1_w_addr2, dw1_w_addr3;
    wire dw1_w_en0, dw1_w_en1, dw1_w_en2, dw1_w_en3;
    wire signed [DATA_W-1:0] dw1_w_data0, dw1_w_data1, dw1_w_data2, dw1_w_data3;
    wire [7:0] dw1_b_addr;
    wire dw1_b_en;
    wire signed [ACC_W-1:0] dw1_b_data;
    wire [15:0] dw1_out_addr;
    wire dw1_out_en;
    wire signed [DATA_W-1:0] dw1_out_data;

    // DW2: verified 4-MAC interface
    wire [15:0] dw2_in_addr0, dw2_in_addr1, dw2_in_addr2, dw2_in_addr3;
    wire dw2_in_en0, dw2_in_en1, dw2_in_en2, dw2_in_en3;
    wire signed [DATA_W-1:0] dw2_in_data0, dw2_in_data1, dw2_in_data2, dw2_in_data3;
    wire [11:0] dw2_w_addr0, dw2_w_addr1, dw2_w_addr2, dw2_w_addr3;
    wire dw2_w_en0, dw2_w_en1, dw2_w_en2, dw2_w_en3;
    wire signed [DATA_W-1:0] dw2_w_data0, dw2_w_data1, dw2_w_data2, dw2_w_data3;
    wire [7:0] dw2_b_addr;
    wire dw2_b_en;
    wire signed [ACC_W-1:0] dw2_b_data;
    wire [15:0] dw2_out_addr;
    wire dw2_out_en;
    wire signed [DATA_W-1:0] dw2_out_data;

    // DW3: verified 4-MAC interface
    wire [15:0] dw3_in_addr0, dw3_in_addr1, dw3_in_addr2, dw3_in_addr3;
    wire dw3_in_en0, dw3_in_en1, dw3_in_en2, dw3_in_en3;
    wire signed [DATA_W-1:0] dw3_in_data0, dw3_in_data1, dw3_in_data2, dw3_in_data3;
    wire [11:0] dw3_w_addr0, dw3_w_addr1, dw3_w_addr2, dw3_w_addr3;
    wire dw3_w_en0, dw3_w_en1, dw3_w_en2, dw3_w_en3;
    wire signed [DATA_W-1:0] dw3_w_data0, dw3_w_data1, dw3_w_data2, dw3_w_data3;
    wire [7:0] dw3_b_addr;
    wire dw3_b_en;
    wire signed [ACC_W-1:0] dw3_b_data;
    wire [15:0] dw3_out_addr;
    wire dw3_out_en;
    wire signed [DATA_W-1:0] dw3_out_data;

    // DW4: verified 4-MAC interface
    wire [15:0] dw4_in_addr0, dw4_in_addr1, dw4_in_addr2, dw4_in_addr3;
    wire dw4_in_en0, dw4_in_en1, dw4_in_en2, dw4_in_en3;
    wire signed [DATA_W-1:0] dw4_in_data0, dw4_in_data1, dw4_in_data2, dw4_in_data3;
    wire [11:0] dw4_w_addr0, dw4_w_addr1, dw4_w_addr2, dw4_w_addr3;
    wire dw4_w_en0, dw4_w_en1, dw4_w_en2, dw4_w_en3;
    wire signed [DATA_W-1:0] dw4_w_data0, dw4_w_data1, dw4_w_data2, dw4_w_data3;
    wire [7:0] dw4_b_addr;
    wire dw4_b_en;
    wire signed [ACC_W-1:0] dw4_b_data;
    wire [15:0] dw4_out_addr;
    wire dw4_out_en;
    wire signed [DATA_W-1:0] dw4_out_data;

    // DW5: verified 4-MAC interface
    wire [15:0] dw5_in_addr0, dw5_in_addr1, dw5_in_addr2, dw5_in_addr3;
    wire dw5_in_en0, dw5_in_en1, dw5_in_en2, dw5_in_en3;
    wire signed [DATA_W-1:0] dw5_in_data0, dw5_in_data1, dw5_in_data2, dw5_in_data3;
    wire [11:0] dw5_w_addr0, dw5_w_addr1, dw5_w_addr2, dw5_w_addr3;
    wire dw5_w_en0, dw5_w_en1, dw5_w_en2, dw5_w_en3;
    wire signed [DATA_W-1:0] dw5_w_data0, dw5_w_data1, dw5_w_data2, dw5_w_data3;
    wire [7:0] dw5_b_addr;
    wire dw5_b_en;
    wire signed [ACC_W-1:0] dw5_b_data;
    wire [15:0] dw5_out_addr;
    wire dw5_out_en;
    wire signed [DATA_W-1:0] dw5_out_data;

    // DW6: verified 4-MAC interface
    wire [15:0] dw6_in_addr0, dw6_in_addr1, dw6_in_addr2, dw6_in_addr3;
    wire dw6_in_en0, dw6_in_en1, dw6_in_en2, dw6_in_en3;
    wire signed [DATA_W-1:0] dw6_in_data0, dw6_in_data1, dw6_in_data2, dw6_in_data3;
    wire [11:0] dw6_w_addr0, dw6_w_addr1, dw6_w_addr2, dw6_w_addr3;
    wire dw6_w_en0, dw6_w_en1, dw6_w_en2, dw6_w_en3;
    wire signed [DATA_W-1:0] dw6_w_data0, dw6_w_data1, dw6_w_data2, dw6_w_data3;
    wire [7:0] dw6_b_addr;
    wire dw6_b_en;
    wire signed [ACC_W-1:0] dw6_b_data;
    wire [15:0] dw6_out_addr;
    wire dw6_out_en;
    wire signed [DATA_W-1:0] dw6_out_data;

    // DW7: verified 4-MAC interface
    wire [15:0] dw7_in_addr0, dw7_in_addr1, dw7_in_addr2, dw7_in_addr3;
    wire dw7_in_en0, dw7_in_en1, dw7_in_en2, dw7_in_en3;
    wire signed [DATA_W-1:0] dw7_in_data0, dw7_in_data1, dw7_in_data2, dw7_in_data3;
    wire [11:0] dw7_w_addr0, dw7_w_addr1, dw7_w_addr2, dw7_w_addr3;
    wire dw7_w_en0, dw7_w_en1, dw7_w_en2, dw7_w_en3;
    wire signed [DATA_W-1:0] dw7_w_data0, dw7_w_data1, dw7_w_data2, dw7_w_data3;
    wire [7:0] dw7_b_addr;
    wire dw7_b_en;
    wire signed [ACC_W-1:0] dw7_b_data;
    wire [15:0] dw7_out_addr;
    wire dw7_out_en;
    wire signed [DATA_W-1:0] dw7_out_data;

    // PW layers use the verified 4-MAC interface.

    wire [15:0] pw1_in_addr0, pw1_in_addr1, pw1_in_addr2, pw1_in_addr3;
    wire pw1_in_en;
    wire signed [DATA_W-1:0] pw1_in_data0, pw1_in_data1, pw1_in_data2, pw1_in_data3;
    wire [15:0] pw1_w_addr0, pw1_w_addr1, pw1_w_addr2, pw1_w_addr3;
    wire pw1_w_en;
    wire signed [DATA_W-1:0] pw1_w_data0, pw1_w_data1, pw1_w_data2, pw1_w_data3;
    wire [7:0] pw1_b_addr;
    wire pw1_b_en;
    wire signed [ACC_W-1:0] pw1_b_data;
    wire [15:0] pw1_out_addr;
    wire pw1_out_en;
    wire signed [DATA_W-1:0] pw1_out_data;

    wire [15:0] pw2_in_addr0, pw2_in_addr1, pw2_in_addr2, pw2_in_addr3;
    wire pw2_in_en;
    wire signed [DATA_W-1:0] pw2_in_data0, pw2_in_data1, pw2_in_data2, pw2_in_data3;
    wire [15:0] pw2_w_addr0, pw2_w_addr1, pw2_w_addr2, pw2_w_addr3;
    wire pw2_w_en;
    wire signed [DATA_W-1:0] pw2_w_data0, pw2_w_data1, pw2_w_data2, pw2_w_data3;
    wire [7:0] pw2_b_addr;
    wire pw2_b_en;
    wire signed [ACC_W-1:0] pw2_b_data;
    wire [15:0] pw2_out_addr;
    wire pw2_out_en;
    wire signed [DATA_W-1:0] pw2_out_data;

    wire [15:0] pw3_in_addr0, pw3_in_addr1, pw3_in_addr2, pw3_in_addr3;
    wire pw3_in_en;
    wire signed [DATA_W-1:0] pw3_in_data0, pw3_in_data1, pw3_in_data2, pw3_in_data3;
    wire [15:0] pw3_w_addr0, pw3_w_addr1, pw3_w_addr2, pw3_w_addr3;
    wire pw3_w_en;
    wire signed [DATA_W-1:0] pw3_w_data0, pw3_w_data1, pw3_w_data2, pw3_w_data3;
    wire [7:0] pw3_b_addr;
    wire pw3_b_en;
    wire signed [ACC_W-1:0] pw3_b_data;
    wire [15:0] pw3_out_addr;
    wire pw3_out_en;
    wire signed [DATA_W-1:0] pw3_out_data;

    wire [15:0] pw4_in_addr0, pw4_in_addr1, pw4_in_addr2, pw4_in_addr3;
    wire pw4_in_en;
    wire signed [DATA_W-1:0] pw4_in_data0, pw4_in_data1, pw4_in_data2, pw4_in_data3;
    wire [15:0] pw4_w_addr0, pw4_w_addr1, pw4_w_addr2, pw4_w_addr3;
    wire pw4_w_en;
    wire signed [DATA_W-1:0] pw4_w_data0, pw4_w_data1, pw4_w_data2, pw4_w_data3;
    wire [7:0] pw4_b_addr;
    wire pw4_b_en;
    wire signed [ACC_W-1:0] pw4_b_data;
    wire [15:0] pw4_out_addr;
    wire pw4_out_en;
    wire signed [DATA_W-1:0] pw4_out_data;

    wire [15:0] pw5_in_addr0, pw5_in_addr1, pw5_in_addr2, pw5_in_addr3;
    wire pw5_in_en;
    wire signed [DATA_W-1:0] pw5_in_data0, pw5_in_data1, pw5_in_data2, pw5_in_data3;
    wire [15:0] pw5_w_addr0, pw5_w_addr1, pw5_w_addr2, pw5_w_addr3;
    wire pw5_w_en;
    wire signed [DATA_W-1:0] pw5_w_data0, pw5_w_data1, pw5_w_data2, pw5_w_data3;
    wire [7:0] pw5_b_addr;
    wire pw5_b_en;
    wire signed [ACC_W-1:0] pw5_b_data;
    wire [15:0] pw5_out_addr;
    wire pw5_out_en;
    wire signed [DATA_W-1:0] pw5_out_data;

    wire [15:0] pw6_in_addr0, pw6_in_addr1, pw6_in_addr2, pw6_in_addr3;
    wire pw6_in_en;
    wire signed [DATA_W-1:0] pw6_in_data0, pw6_in_data1, pw6_in_data2, pw6_in_data3;
    wire [15:0] pw6_w_addr0, pw6_w_addr1, pw6_w_addr2, pw6_w_addr3;
    wire pw6_w_en;
    wire signed [DATA_W-1:0] pw6_w_data0, pw6_w_data1, pw6_w_data2, pw6_w_data3;
    wire [7:0] pw6_b_addr;
    wire pw6_b_en;
    wire signed [ACC_W-1:0] pw6_b_data;
    wire [15:0] pw6_out_addr;
    wire pw6_out_en;
    wire signed [DATA_W-1:0] pw6_out_data;

    wire [15:0] pw7_in_addr0, pw7_in_addr1, pw7_in_addr2, pw7_in_addr3;
    wire pw7_in_en;
    wire signed [DATA_W-1:0] pw7_in_data0, pw7_in_data1, pw7_in_data2, pw7_in_data3;
    wire [15:0] pw7_w_addr0, pw7_w_addr1, pw7_w_addr2, pw7_w_addr3;
    wire pw7_w_en;
    wire signed [DATA_W-1:0] pw7_w_data0, pw7_w_data1, pw7_w_data2, pw7_w_data3;
    wire [7:0] pw7_b_addr;
    wire pw7_b_en;
    wire signed [ACC_W-1:0] pw7_b_data;
    wire [15:0] pw7_out_addr;
    wire pw7_out_en;
    wire signed [DATA_W-1:0] pw7_out_data;

    // ------------------------------------------------------------
    // Activation BRAM ping-pong: 2 regions x 4 BANKS.
    //
    // The old design used 4 complete copies per region so that the
    // 4-MAC engines could read four activations in one cycle.
    // That replicated the entire 64K activation memory 4 times.
    //
    // New layout:
    //   Region 0 -> 4 banks, each DEPTH/4
    //   Region 1 -> 4 banks, each DEPTH/4
    //
    // Logical activation address remains unchanged at the engine
    // interfaces.  Only the physical bank/local-address mapping is
    // changed here.
    //
    // Bank function:
    //   bank = (channel + x - y) mod 4
    //
    // For the existing 4-MAC access patterns this gives four distinct
    // banks for both DW and PW reads.
    // The local address is simply logical_addr >> 2.
    // ------------------------------------------------------------
    wire act_wr_en;
    wire [15:0] act_wr_addr;
    wire signed [DATA_W-1:0] act_wr_data;
    wire act_wr_region;

    wire [3:0] act_rd_en;
    wire [15:0] act_rd_addr0, act_rd_addr1, act_rd_addr2, act_rd_addr3;
    wire act_rd_region;
    wire signed [DATA_W-1:0] act_rd_data0, act_rd_data1, act_rd_data2, act_rd_data3;

    // GAP read interface must be declared before it is referenced by
    // the activation-memory mux below.
    wire [15:0] gap_in_addr;
    wire        gap_in_en;
    wire signed [DATA_W-1:0] gap_in_data;

    // Width of the logical feature map being read.
    // DW reads use the INPUT feature-map width; PW reads use the
    // pointwise input feature-map width. GAP reads the final 8x8 map.
    reg [5:0] act_rd_w;
    always @(*) begin
        case (state)
            T_DW1: act_rd_w = 6'd32;
            T_PW1: act_rd_w = 6'd32;
            T_DW2: act_rd_w = 6'd32;
            T_PW2: act_rd_w = 6'd16;
            T_DW3: act_rd_w = 6'd16;
            T_PW3: act_rd_w = 6'd16;
            T_DW4: act_rd_w = 6'd16;
            T_PW4: act_rd_w = 6'd8;
            T_DW5: act_rd_w = 6'd8;
            T_PW5: act_rd_w = 6'd8;
            T_DW6: act_rd_w = 6'd8;
            T_PW6: act_rd_w = 6'd8;
            T_DW7: act_rd_w = 6'd8;
            T_PW7: act_rd_w = 6'd8;
            T_GAP: act_rd_w = 6'd8;
            default: act_rd_w = 6'd8;
        endcase
    end

    // Output feature-map width for writes.
    reg [5:0] act_wr_w;
    always @(*) begin
        case (state)
            T_STEM: act_wr_w = 6'd32;
            T_DW1:  act_wr_w = 6'd32;
            T_PW1:  act_wr_w = 6'd32;
            T_DW2:  act_wr_w = 6'd16;
            T_PW2:  act_wr_w = 6'd16;
            T_DW3:  act_wr_w = 6'd16;
            T_PW3:  act_wr_w = 6'd16; // PW3 output is 128x16x16
            T_DW4:  act_wr_w = 6'd8;
            T_PW4:  act_wr_w = 6'd8;
            T_DW5:  act_wr_w = 6'd8;
            T_PW5:  act_wr_w = 6'd8;
            T_DW6:  act_wr_w = 6'd8;
            T_PW6:  act_wr_w = 6'd8;
            T_DW7:  act_wr_w = 6'd8;
            T_PW7:  act_wr_w = 6'd8;
            default: act_wr_w = 6'd8;
        endcase
    end

    // Convert logical linear activation address to the bank number.
    // Because all feature-map widths are powers of two (32/16/8),
    // this is implemented using bit slices rather than division.
    function automatic [1:0] activation_bank;
        input [15:0] addr;
        input [5:0]  w;
        reg [15:0] ch;
        reg [15:0] x;
        reg [15:0] y;
        begin
            ch = 16'd0;
            x  = 16'd0;
            y  = 16'd0;

            case (w)
                6'd32: begin
                    ch = addr[15:10];
                    y  = addr[9:5];
                    x  = addr[4:0];
                end
                6'd16: begin
                    ch = addr[15:8];
                    y  = addr[7:4];
                    x  = addr[3:0];
                end
                default: begin // 8x8
                    ch = addr[15:6];
                    y  = addr[5:3];
                    x  = addr[2:0];
                end
            endcase

            activation_bank = ch[1:0] + x[1:0] - y[1:0];
        end
    endfunction

    wire [1:0] act_rd_bank0 = activation_bank(act_rd_addr0, act_rd_w);
    wire [1:0] act_rd_bank1 = activation_bank(act_rd_addr1, act_rd_w);
    wire [1:0] act_rd_bank2 = activation_bank(act_rd_addr2, act_rd_w);
    wire [1:0] act_rd_bank3 = activation_bank(act_rd_addr3, act_rd_w);

    wire [1:0] act_wr_bank = activation_bank(act_wr_addr, act_wr_w);

    wire [13:0] act_rd_local0 = act_rd_addr0[15:2];
    wire [13:0] act_rd_local1 = act_rd_addr1[15:2];
    wire [13:0] act_rd_local2 = act_rd_addr2[15:2];
    wire [13:0] act_rd_local3 = act_rd_addr3[15:2];
    wire [13:0] act_wr_local  = act_wr_addr[15:2];

    wire r0_wr_en = act_wr_en && !act_wr_region;
    wire r1_wr_en = act_wr_en &&  act_wr_region;

    wire [3:0] r0_rd_en = !act_rd_region ? act_rd_en : 4'b0000;
    wire [3:0] r1_rd_en =  act_rd_region ? act_rd_en : 4'b0000;

    wire signed [DATA_W-1:0] r0_d0, r0_d1, r0_d2, r0_d3;
    wire signed [DATA_W-1:0] r1_d0, r1_d1, r1_d2, r1_d3;

    activation_bram_4bank #(
        .DATA_W(DATA_W),
        .DEPTH(ACT_DEPTH)
    ) u_act_r0 (
        .clk(clk_50),
        .wr_en(r0_wr_en),
        .wr_bank(act_wr_bank),
        .wr_addr({2'b00, act_wr_local}),
        .wr_data(act_wr_data),
        .rd_en0(r0_rd_en[0]), .rd_bank0(act_rd_bank0), .rd_addr0({2'b00, act_rd_local0}), .rd_data0(r0_d0),
        .rd_en1(r0_rd_en[1]), .rd_bank1(act_rd_bank1), .rd_addr1({2'b00, act_rd_local1}), .rd_data1(r0_d1),
        .rd_en2(r0_rd_en[2]), .rd_bank2(act_rd_bank2), .rd_addr2({2'b00, act_rd_local2}), .rd_data2(r0_d2),
        .rd_en3(r0_rd_en[3]), .rd_bank3(act_rd_bank3), .rd_addr3({2'b00, act_rd_local3}), .rd_data3(r0_d3)
    );

    activation_bram_4bank #(
        .DATA_W(DATA_W),
        .DEPTH(ACT_DEPTH)
    ) u_act_r1 (
        .clk(clk_50),
        .wr_en(r1_wr_en),
        .wr_bank(act_wr_bank),
        .wr_addr({2'b00, act_wr_local}),
        .wr_data(act_wr_data),
        .rd_en0(r1_rd_en[0]), .rd_bank0(act_rd_bank0), .rd_addr0({2'b00, act_rd_local0}), .rd_data0(r1_d0),
        .rd_en1(r1_rd_en[1]), .rd_bank1(act_rd_bank1), .rd_addr1({2'b00, act_rd_local1}), .rd_data1(r1_d1),
        .rd_en2(r1_rd_en[2]), .rd_bank2(act_rd_bank2), .rd_addr2({2'b00, act_rd_local2}), .rd_data2(r1_d2),
        .rd_en3(r1_rd_en[3]), .rd_bank3(act_rd_bank3), .rd_addr3({2'b00, act_rd_local3}), .rd_data3(r1_d3)
    );

    // The activation BRAM has one-cycle synchronous read latency.
    // Therefore the region used to select the returned data must be
    // delayed by one cycle together with the BRAM output.
    reg act_rd_region_q;

    always @(posedge clk_50) begin
        if (reset) begin
            act_rd_region_q <= 1'b0;
        end
        else begin
            act_rd_region_q <= act_rd_region;
        end
    end

    assign act_rd_data0 = act_rd_region_q ? r1_d0 : r0_d0;
    assign act_rd_data1 = act_rd_region_q ? r1_d1 : r0_d1;
    assign act_rd_data2 = act_rd_region_q ? r1_d2 : r0_d2;
    assign act_rd_data3 = act_rd_region_q ? r1_d3 : r0_d3;

    // Region convention (strict ping-pong, every layer reads what the
    // previous layer wrote):
    //   STEM        : writes R0
    //   every DWn   : reads R0 (previous PW / stem output), writes R1
    //   every PWn   : reads R1 (DW output),                 writes R0
    //   GAP         : reads R0 (PW7 output)
    // The old scheme flipped the parity every block, so DW2 read R1
    // (stale DW1 data) instead of R0 (PW1 output).
    function automatic integer dw_rd_region;
        input integer n;
        begin dw_rd_region = 0; end
    endfunction
    function automatic integer dw_wr_region;
        input integer n;
        begin dw_wr_region = 1; end
    endfunction
    function automatic integer pw_rd_region;
        input integer n;
        begin pw_rd_region = 1; end
    endfunction
    function automatic integer pw_wr_region;
        input integer n;
        begin pw_wr_region = 0; end
    endfunction

    assign act_rd_region =
        (state==T_DW1) ? dw_rd_region(1) :
        (state==T_PW1) ? pw_rd_region(1) :
        (state==T_DW2) ? dw_rd_region(2) :
        (state==T_PW2) ? pw_rd_region(2) :
        (state==T_DW3) ? dw_rd_region(3) :
        (state==T_PW3) ? pw_rd_region(3) :
        (state==T_DW4) ? dw_rd_region(4) :
        (state==T_PW4) ? pw_rd_region(4) :
        (state==T_DW5) ? dw_rd_region(5) :
        (state==T_PW5) ? pw_rd_region(5) :
        (state==T_DW6) ? dw_rd_region(6) :
        (state==T_PW6) ? pw_rd_region(6) :
        (state==T_DW7) ? dw_rd_region(7) :
        (state==T_PW7) ? pw_rd_region(7) :
        (state==T_GAP) ? pw_wr_region(7) : 1'b0;

    assign act_rd_en =
        (state==T_DW1) ? {dw1_in_en3,dw1_in_en2,dw1_in_en1,dw1_in_en0} :
        (state==T_PW1) ? {4{pw1_in_en}} :
        (state==T_DW2) ? {dw2_in_en3,dw2_in_en2,dw2_in_en1,dw2_in_en0} :
        (state==T_PW2) ? {4{pw2_in_en}} :
        (state==T_DW3) ? {dw3_in_en3,dw3_in_en2,dw3_in_en1,dw3_in_en0} :
        (state==T_PW3) ? {4{pw3_in_en}} :
        (state==T_DW4) ? {dw4_in_en3,dw4_in_en2,dw4_in_en1,dw4_in_en0} :
        (state==T_PW4) ? {4{pw4_in_en}} :
        (state==T_DW5) ? {dw5_in_en3,dw5_in_en2,dw5_in_en1,dw5_in_en0} :
        (state==T_PW5) ? {4{pw5_in_en}} :
        (state==T_DW6) ? {dw6_in_en3,dw6_in_en2,dw6_in_en1,dw6_in_en0} :
        (state==T_PW6) ? {4{pw6_in_en}} :
        (state==T_DW7) ? {dw7_in_en3,dw7_in_en2,dw7_in_en1,dw7_in_en0} :
        (state==T_PW7) ? {4{pw7_in_en}} :
        (state==T_GAP) ? {3'b000,gap_in_en} : 4'b0000;

    assign act_rd_addr0 =
        (state==T_DW1) ? dw1_in_addr0 :
        (state==T_PW1) ? pw1_in_addr0 :
        (state==T_DW2) ? dw2_in_addr0 :
        (state==T_PW2) ? pw2_in_addr0 :
        (state==T_DW3) ? dw3_in_addr0 :
        (state==T_PW3) ? pw3_in_addr0 :
        (state==T_DW4) ? dw4_in_addr0 :
        (state==T_PW4) ? pw4_in_addr0 :
        (state==T_DW5) ? dw5_in_addr0 :
        (state==T_PW5) ? pw5_in_addr0 :
        (state==T_DW6) ? dw6_in_addr0 :
        (state==T_PW6) ? pw6_in_addr0 :
        (state==T_DW7) ? dw7_in_addr0 :
        (state==T_PW7) ? pw7_in_addr0 :
        (state==T_GAP) ? gap_in_addr : 16'd0;

    assign act_rd_addr1 =
        (state==T_DW1) ? dw1_in_addr1 :
        (state==T_PW1) ? pw1_in_addr1 :
        (state==T_DW2) ? dw2_in_addr1 :
        (state==T_PW2) ? pw2_in_addr1 :
        (state==T_DW3) ? dw3_in_addr1 :
        (state==T_PW3) ? pw3_in_addr1 :
        (state==T_DW4) ? dw4_in_addr1 :
        (state==T_PW4) ? pw4_in_addr1 :
        (state==T_DW5) ? dw5_in_addr1 :
        (state==T_PW5) ? pw5_in_addr1 :
        (state==T_DW6) ? dw6_in_addr1 :
        (state==T_PW6) ? pw6_in_addr1 :
        (state==T_DW7) ? dw7_in_addr1 :
        (state==T_PW7) ? pw7_in_addr1 : 16'd0;

    assign act_rd_addr2 =
        (state==T_DW1) ? dw1_in_addr2 :
        (state==T_PW1) ? pw1_in_addr2 :
        (state==T_DW2) ? dw2_in_addr2 :
        (state==T_PW2) ? pw2_in_addr2 :
        (state==T_DW3) ? dw3_in_addr2 :
        (state==T_PW3) ? pw3_in_addr2 :
        (state==T_DW4) ? dw4_in_addr2 :
        (state==T_PW4) ? pw4_in_addr2 :
        (state==T_DW5) ? dw5_in_addr2 :
        (state==T_PW5) ? pw5_in_addr2 :
        (state==T_DW6) ? dw6_in_addr2 :
        (state==T_PW6) ? pw6_in_addr2 :
        (state==T_DW7) ? dw7_in_addr2 :
        (state==T_PW7) ? pw7_in_addr2 : 16'd0;

    assign act_rd_addr3 =
        (state==T_DW1) ? dw1_in_addr3 :
        (state==T_PW1) ? pw1_in_addr3 :
        (state==T_DW2) ? dw2_in_addr3 :
        (state==T_PW2) ? pw2_in_addr3 :
        (state==T_DW3) ? dw3_in_addr3 :
        (state==T_PW3) ? pw3_in_addr3 :
        (state==T_DW4) ? dw4_in_addr3 :
        (state==T_PW4) ? pw4_in_addr3 :
        (state==T_DW5) ? dw5_in_addr3 :
        (state==T_PW5) ? pw5_in_addr3 :
        (state==T_DW6) ? dw6_in_addr3 :
        (state==T_PW6) ? pw6_in_addr3 :
        (state==T_DW7) ? dw7_in_addr3 :
        (state==T_PW7) ? pw7_in_addr3 : 16'd0;

    // Route memory data to active engine.
    assign dw1_in_data0 = act_rd_data0;
    assign dw1_in_data1 = act_rd_data1;
    assign dw1_in_data2 = act_rd_data2;
    assign dw1_in_data3 = act_rd_data3;
    assign pw1_in_data0 = act_rd_data0;
    assign pw1_in_data1 = act_rd_data1;
    assign pw1_in_data2 = act_rd_data2;
    assign pw1_in_data3 = act_rd_data3;

    assign dw2_in_data0 = act_rd_data0;
    assign dw2_in_data1 = act_rd_data1;
    assign dw2_in_data2 = act_rd_data2;
    assign dw2_in_data3 = act_rd_data3;
    assign pw2_in_data0 = act_rd_data0;
    assign pw2_in_data1 = act_rd_data1;
    assign pw2_in_data2 = act_rd_data2;
    assign pw2_in_data3 = act_rd_data3;

    assign dw3_in_data0 = act_rd_data0;
    assign dw3_in_data1 = act_rd_data1;
    assign dw3_in_data2 = act_rd_data2;
    assign dw3_in_data3 = act_rd_data3;
    assign pw3_in_data0 = act_rd_data0;
    assign pw3_in_data1 = act_rd_data1;
    assign pw3_in_data2 = act_rd_data2;
    assign pw3_in_data3 = act_rd_data3;

    assign dw4_in_data0 = act_rd_data0;
    assign dw4_in_data1 = act_rd_data1;
    assign dw4_in_data2 = act_rd_data2;
    assign dw4_in_data3 = act_rd_data3;
    assign pw4_in_data0 = act_rd_data0;
    assign pw4_in_data1 = act_rd_data1;
    assign pw4_in_data2 = act_rd_data2;
    assign pw4_in_data3 = act_rd_data3;

    assign dw5_in_data0 = act_rd_data0;
    assign dw5_in_data1 = act_rd_data1;
    assign dw5_in_data2 = act_rd_data2;
    assign dw5_in_data3 = act_rd_data3;
    assign pw5_in_data0 = act_rd_data0;
    assign pw5_in_data1 = act_rd_data1;
    assign pw5_in_data2 = act_rd_data2;
    assign pw5_in_data3 = act_rd_data3;

    assign dw6_in_data0 = act_rd_data0;
    assign dw6_in_data1 = act_rd_data1;
    assign dw6_in_data2 = act_rd_data2;
    assign dw6_in_data3 = act_rd_data3;
    assign pw6_in_data0 = act_rd_data0;
    assign pw6_in_data1 = act_rd_data1;
    assign pw6_in_data2 = act_rd_data2;
    assign pw6_in_data3 = act_rd_data3;

    assign dw7_in_data0 = act_rd_data0;
    assign dw7_in_data1 = act_rd_data1;
    assign dw7_in_data2 = act_rd_data2;
    assign dw7_in_data3 = act_rd_data3;
    assign pw7_in_data0 = act_rd_data0;
    assign pw7_in_data1 = act_rd_data1;
    assign pw7_in_data2 = act_rd_data2;
    assign pw7_in_data3 = act_rd_data3;

    // Writes to the selected ping-pong region.
    assign act_wr_en =
        (state==T_STEM) ? stem_o_en :
        (state==T_DW1) ? dw1_out_en :
        (state==T_PW1) ? pw1_out_en :
        (state==T_DW2) ? dw2_out_en :
        (state==T_PW2) ? pw2_out_en :
        (state==T_DW3) ? dw3_out_en :
        (state==T_PW3) ? pw3_out_en :
        (state==T_DW4) ? dw4_out_en :
        (state==T_PW4) ? pw4_out_en :
        (state==T_DW5) ? dw5_out_en :
        (state==T_PW5) ? pw5_out_en :
        (state==T_DW6) ? dw6_out_en :
        (state==T_PW6) ? pw6_out_en :
        (state==T_DW7) ? dw7_out_en :
        (state==T_PW7) ? pw7_out_en : 1'b0;

    assign act_wr_addr =
        (state==T_STEM) ? stem_o_addr :
        (state==T_DW1) ? dw1_out_addr :
        (state==T_PW1) ? pw1_out_addr :
        (state==T_DW2) ? dw2_out_addr :
        (state==T_PW2) ? pw2_out_addr :
        (state==T_DW3) ? dw3_out_addr :
        (state==T_PW3) ? pw3_out_addr :
        (state==T_DW4) ? dw4_out_addr :
        (state==T_PW4) ? pw4_out_addr :
        (state==T_DW5) ? dw5_out_addr :
        (state==T_PW5) ? pw5_out_addr :
        (state==T_DW6) ? dw6_out_addr :
        (state==T_PW6) ? pw6_out_addr :
        (state==T_DW7) ? dw7_out_addr :
        (state==T_PW7) ? pw7_out_addr : 16'd0;

    assign act_wr_data =
        (state==T_STEM) ? stem_o_data :
        (state==T_DW1) ? dw1_out_data :
        (state==T_PW1) ? pw1_out_data :
        (state==T_DW2) ? dw2_out_data :
        (state==T_PW2) ? pw2_out_data :
        (state==T_DW3) ? dw3_out_data :
        (state==T_PW3) ? pw3_out_data :
        (state==T_DW4) ? dw4_out_data :
        (state==T_PW4) ? pw4_out_data :
        (state==T_DW5) ? dw5_out_data :
        (state==T_PW5) ? pw5_out_data :
        (state==T_DW6) ? dw6_out_data :
        (state==T_PW6) ? pw6_out_data :
        (state==T_DW7) ? dw7_out_data :
        (state==T_PW7) ? pw7_out_data : {DATA_W{1'b0}};

    assign act_wr_region =
        (state==T_STEM) ? 1'b0 :
        (state==T_DW1) ? dw_wr_region(1) :
        (state==T_PW1) ? pw_wr_region(1) :
        (state==T_DW2) ? dw_wr_region(2) :
        (state==T_PW2) ? pw_wr_region(2) :
        (state==T_DW3) ? dw_wr_region(3) :
        (state==T_PW3) ? pw_wr_region(3) :
        (state==T_DW4) ? dw_wr_region(4) :
        (state==T_PW4) ? pw_wr_region(4) :
        (state==T_DW5) ? dw_wr_region(5) :
        (state==T_PW5) ? pw_wr_region(5) :
        (state==T_DW6) ? dw_wr_region(6) :
        (state==T_PW6) ? pw_wr_region(6) :
        (state==T_DW7) ? dw_wr_region(7) :
        (state==T_PW7) ? pw_wr_region(7) : 1'b0;

    // ------------------------------------------------------------
    // INPUT IMAGE BRAM - 4 replicas for STEM 4-MAC
    // ------------------------------------------------------------
    input_image_bram #(.DATA_W(DATA_W), .DEPTH(3072), .MEM_FILE(INPUT_MEM_FILE)) u_input0 (
        .clk(clk_50), .wr_en(image_wr_en_25), .wr_addr(image_wr_addr), .wr_data(image_wr_data),
        .rd_en(stem_img_en0), .rd_addr(stem_img_addr0), .rd_data(stem_img_data0)
    );
    input_image_bram #(.DATA_W(DATA_W), .DEPTH(3072), .MEM_FILE(INPUT_MEM_FILE)) u_input1 (
        .clk(clk_50), .wr_en(image_wr_en_25), .wr_addr(image_wr_addr), .wr_data(image_wr_data),
        .rd_en(stem_img_en1), .rd_addr(stem_img_addr1), .rd_data(stem_img_data1)
    );
    input_image_bram #(.DATA_W(DATA_W), .DEPTH(3072), .MEM_FILE(INPUT_MEM_FILE)) u_input2 (
        .clk(clk_50), .wr_en(image_wr_en_25), .wr_addr(image_wr_addr), .wr_data(image_wr_data),
        .rd_en(stem_img_en2), .rd_addr(stem_img_addr2), .rd_data(stem_img_data2)
    );
    input_image_bram #(.DATA_W(DATA_W), .DEPTH(3072), .MEM_FILE(INPUT_MEM_FILE)) u_input3 (
        .clk(clk_50), .wr_en(image_wr_en_25), .wr_addr(image_wr_addr), .wr_data(image_wr_data),
        .rd_en(stem_img_en3), .rd_addr(stem_img_addr3), .rd_data(stem_img_data3)
    );


    // FC weight signals are declared here because the shared weight ROM
    // is also reused by FC.
    wire [15:0] fc_weight_addr;
    wire fc_weight_en;
    wire signed [DATA_W-1:0] fc_weight_data;

    // ------------------------------------------------------------
    // SHARED PACKED WEIGHT ROM
    // ------------------------------------------------------------
    // One physical 32-bit ROM contains all weights, in the padded
    // convention (DW channels padded to 12 bytes/channel so every
    // channel starts on a 4-byte-aligned word boundary; PW/stem/FC
    // are unpadded since their channel counts are already multiples
    // of 4). Four consecutive INT8 weights are packed into one word:
    //   [ 7: 0] = W0
    //   [15: 8] = W1
    //   [23:16] = W2
    //   [31:24] = W3
    //
    // Layer base addresses are packed-word addresses.
    // Only the currently active layer drives the shared ROM.
    //
    // FIX: these offsets were stale (pre-dated the DW weight padding
    // fix). Recomputed from model.py's channel counts and verified
    // against generate_address_map.py's own printed offsets
    // (offset/4 for each layer matches exactly). Total: 69,040 words
    // (276,160 bytes), not the old 68,176/272,704.
    // ------------------------------------------------------------

    localparam [16:0] WT_BASE_STEM = 17'd0;
    localparam [16:0] WT_BASE_DW1  = 17'd432;
    localparam [16:0] WT_BASE_PW1  = 17'd624;
    localparam [16:0] WT_BASE_DW2  = 17'd1648;
    localparam [16:0] WT_BASE_PW2  = 17'd1840;
    localparam [16:0] WT_BASE_DW3  = 17'd3888;
    localparam [16:0] WT_BASE_PW3  = 17'd4272;
    localparam [16:0] WT_BASE_DW4  = 17'd8368;
    localparam [16:0] WT_BASE_PW4  = 17'd8752;
    localparam [16:0] WT_BASE_DW5  = 17'd16944;
    localparam [16:0] WT_BASE_PW5  = 17'd17712;
    localparam [16:0] WT_BASE_DW6  = 17'd34096;
    localparam [16:0] WT_BASE_PW6  = 17'd34864;
    localparam [16:0] WT_BASE_DW7  = 17'd51248;
    localparam [16:0] WT_BASE_PW7  = 17'd52016;
    localparam [16:0] WT_BASE_FC   = 17'd68400;

    wire [16:0] shared_weight_addr;
    wire        shared_weight_en;
    wire [31:0] shared_weight_word;

    reg  [16:0] shared_weight_addr_mux;
    reg         shared_weight_en_mux;

    always @* begin
        shared_weight_addr_mux = 17'd0;
        shared_weight_en_mux   = 1'b0;

        case (state)
            T_DW1: begin
                shared_weight_addr_mux = WT_BASE_DW1 + {5'd0,dw1_w_addr0};
                shared_weight_en_mux   = dw1_w_en0;
            end

            T_PW1: begin
                shared_weight_addr_mux = WT_BASE_PW1 + {1'd0,pw1_w_addr0[15:2]};
                shared_weight_en_mux   = pw1_w_en;
            end

            T_DW2: begin
                shared_weight_addr_mux = WT_BASE_DW2 + {5'd0,dw2_w_addr0};
                shared_weight_en_mux   = dw2_w_en0;
            end

            T_PW2: begin
                shared_weight_addr_mux = WT_BASE_PW2 + {1'd0,pw2_w_addr0[15:2]};
                shared_weight_en_mux   = pw2_w_en;
            end

            T_DW3: begin
                shared_weight_addr_mux = WT_BASE_DW3 + {5'd0,dw3_w_addr0};
                shared_weight_en_mux   = dw3_w_en0;
            end

            T_PW3: begin
                shared_weight_addr_mux = WT_BASE_PW3 + {1'd0,pw3_w_addr0[15:2]};
                shared_weight_en_mux   = pw3_w_en;
            end

            T_DW4: begin
                shared_weight_addr_mux = WT_BASE_DW4 + {5'd0,dw4_w_addr0};
                shared_weight_en_mux   = dw4_w_en0;
            end

            T_PW4: begin
                shared_weight_addr_mux = WT_BASE_PW4 + {1'd0,pw4_w_addr0[15:2]};
                shared_weight_en_mux   = pw4_w_en;
            end

            T_DW5: begin
                shared_weight_addr_mux = WT_BASE_DW5 + {5'd0,dw5_w_addr0};
                shared_weight_en_mux   = dw5_w_en0;
            end

            T_PW5: begin
                shared_weight_addr_mux = WT_BASE_PW5 + {1'd0,pw5_w_addr0[15:2]};
                shared_weight_en_mux   = pw5_w_en;
            end

            T_DW6: begin
                shared_weight_addr_mux = WT_BASE_DW6 + {5'd0,dw6_w_addr0};
                shared_weight_en_mux   = dw6_w_en0;
            end

            T_PW6: begin
                shared_weight_addr_mux = WT_BASE_PW6 + {1'd0,pw6_w_addr0[15:2]};
                shared_weight_en_mux   = pw6_w_en;
            end

            T_DW7: begin
                shared_weight_addr_mux = WT_BASE_DW7 + {5'd0,dw7_w_addr0};
                shared_weight_en_mux   = dw7_w_en0;
            end

            T_PW7: begin
                shared_weight_addr_mux = WT_BASE_PW7 + {1'd0,pw7_w_addr0[15:2]};
                shared_weight_en_mux   = pw7_w_en;
            end

            T_FC: begin
                shared_weight_addr_mux = WT_BASE_FC + {5'd0,fc_weight_addr[11:2]};
                shared_weight_en_mux   = fc_weight_en;
            end

            default: begin
                shared_weight_addr_mux = 17'd0;
                shared_weight_en_mux   = 1'b0;
            end
        endcase
    end

    assign shared_weight_addr = shared_weight_addr_mux;
    assign shared_weight_en   = shared_weight_en_mux;

    weight_rom #(
    .DATA_W(DATA_W),
    .ADDR_W(17),
    .DEPTH(69040),

    .MEM_FILE_B0(
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b0.mem"
    ),
    .MEM_FILE_B1(
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b1.mem"
    ),
    .MEM_FILE_B2(
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b2.mem"
    ),
    .MEM_FILE_B3(
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/weights_packed_b3.mem"
    )
    ) u_shared_weight_rom (
    .clk     (clk_50),
    .rd_en   (shared_weight_en),
    .rd_addr (shared_weight_addr),
    .rd_data (shared_weight_word)
);

    // The four-MAC engines use four consecutive weights from the
    // packed word.  The verified address generators start each
    // four-MAC group at a 4-weight boundary.
    wire signed [DATA_W-1:0] shared_w0 = shared_weight_word[7:0];
    wire signed [DATA_W-1:0] shared_w1 = shared_weight_word[15:8];
    wire signed [DATA_W-1:0] shared_w2 = shared_weight_word[23:16];
    wire signed [DATA_W-1:0] shared_w3 = shared_weight_word[31:24];

    // ------------------------------------------------------------
    // STEM weights: four independent byte-wide ROM copies.
    //
    // The stem's four MAC lanes read weights in op order
    // (op = ky*9 + kx*3 + cin) but the weight file is stored as
    // [oc][ic][ky][kx] with 27 bytes per output channel (not a
    // multiple of 4).  The four lanes therefore do NOT fall inside one
    // aligned 32-bit word, so the shared packed ROM cannot serve them.
    // Each lane gets its own ROM addressed by the full byte address,
    // exactly the configuration the stem was verified with standalone.
    // ------------------------------------------------------------
    localparam integer STEM_W_DEPTH = 1728;

    reg signed [DATA_W-1:0] stem_wmem0 [0:STEM_W_DEPTH-1];
    reg signed [DATA_W-1:0] stem_wmem1 [0:STEM_W_DEPTH-1];
    reg signed [DATA_W-1:0] stem_wmem2 [0:STEM_W_DEPTH-1];
    reg signed [DATA_W-1:0] stem_wmem3 [0:STEM_W_DEPTH-1];

    reg signed [DATA_W-1:0] stem_w_data0_r = {DATA_W{1'b0}};
    reg signed [DATA_W-1:0] stem_w_data1_r = {DATA_W{1'b0}};
    reg signed [DATA_W-1:0] stem_w_data2_r = {DATA_W{1'b0}};
    reg signed [DATA_W-1:0] stem_w_data3_r = {DATA_W{1'b0}};

    initial begin
        $readmemh(STEM_WEIGHT_FILE, stem_wmem0);
        $readmemh(STEM_WEIGHT_FILE, stem_wmem1);
        $readmemh(STEM_WEIGHT_FILE, stem_wmem2);
        $readmemh(STEM_WEIGHT_FILE, stem_wmem3);
    end

    always @(posedge clk_50) begin
        if (stem_w_en0) stem_w_data0_r <= stem_wmem0[stem_w_addr0];
        if (stem_w_en1) stem_w_data1_r <= stem_wmem1[stem_w_addr1];
        if (stem_w_en2) stem_w_data2_r <= stem_wmem2[stem_w_addr2];
        if (stem_w_en3) stem_w_data3_r <= stem_wmem3[stem_w_addr3];
    end

    assign stem_w_data0 = stem_w_data0_r;
    assign stem_w_data1 = stem_w_data1_r;
    assign stem_w_data2 = stem_w_data2_r;
    assign stem_w_data3 = stem_w_data3_r;

    assign dw1_w_data0 = shared_w0;
    assign dw1_w_data1 = shared_w1;
    assign dw1_w_data2 = shared_w2;
    assign dw1_w_data3 = shared_w3;

    assign dw2_w_data0 = shared_w0;
    assign dw2_w_data1 = shared_w1;
    assign dw2_w_data2 = shared_w2;
    assign dw2_w_data3 = shared_w3;

    assign dw3_w_data0 = shared_w0;
    assign dw3_w_data1 = shared_w1;
    assign dw3_w_data2 = shared_w2;
    assign dw3_w_data3 = shared_w3;

    assign dw4_w_data0 = shared_w0;
    assign dw4_w_data1 = shared_w1;
    assign dw4_w_data2 = shared_w2;
    assign dw4_w_data3 = shared_w3;

    assign dw5_w_data0 = shared_w0;
    assign dw5_w_data1 = shared_w1;
    assign dw5_w_data2 = shared_w2;
    assign dw5_w_data3 = shared_w3;

    assign dw6_w_data0 = shared_w0;
    assign dw6_w_data1 = shared_w1;
    assign dw6_w_data2 = shared_w2;
    assign dw6_w_data3 = shared_w3;

    assign dw7_w_data0 = shared_w0;
    assign dw7_w_data1 = shared_w1;
    assign dw7_w_data2 = shared_w2;
    assign dw7_w_data3 = shared_w3;

    assign pw1_w_data0 = shared_w0;
    assign pw1_w_data1 = shared_w1;
    assign pw1_w_data2 = shared_w2;
    assign pw1_w_data3 = shared_w3;

    assign pw2_w_data0 = shared_w0;
    assign pw2_w_data1 = shared_w1;
    assign pw2_w_data2 = shared_w2;
    assign pw2_w_data3 = shared_w3;

    assign pw3_w_data0 = shared_w0;
    assign pw3_w_data1 = shared_w1;
    assign pw3_w_data2 = shared_w2;
    assign pw3_w_data3 = shared_w3;

    assign pw4_w_data0 = shared_w0;
    assign pw4_w_data1 = shared_w1;
    assign pw4_w_data2 = shared_w2;
    assign pw4_w_data3 = shared_w3;

    assign pw5_w_data0 = shared_w0;
    assign pw5_w_data1 = shared_w1;
    assign pw5_w_data2 = shared_w2;
    assign pw5_w_data3 = shared_w3;

    assign pw6_w_data0 = shared_w0;
    assign pw6_w_data1 = shared_w1;
    assign pw6_w_data2 = shared_w2;
    assign pw6_w_data3 = shared_w3;

    assign pw7_w_data0 = shared_w0;
    assign pw7_w_data1 = shared_w1;
    assign pw7_w_data2 = shared_w2;
    assign pw7_w_data3 = shared_w3;

    // FC uses one INT8 weight at a time.  Its byte select is delayed
    // one cycle to match the synchronous shared ROM read.
    reg [1:0] fc_weight_sel_d;

    always @(posedge clk_50) begin
        if (reset)
            fc_weight_sel_d <= 2'd0;
        else if (fc_weight_en)
            fc_weight_sel_d <= fc_weight_addr[1:0];
    end

    reg signed [DATA_W-1:0] fc_weight_data_mux;

    always @* begin
        case (fc_weight_sel_d)
            2'd0: fc_weight_data_mux = shared_weight_word[7:0];
            2'd1: fc_weight_data_mux = shared_weight_word[15:8];
            2'd2: fc_weight_data_mux = shared_weight_word[23:16];
            default: fc_weight_data_mux = shared_weight_word[31:24];
        endcase
    end

    assign fc_weight_data = fc_weight_data_mux;


    // ------------------------------------------------------------
    // STEM - 4 MAC/cycle
    // ------------------------------------------------------------



bias_rom #(.ACC_W(ACC_W), .ADDR_W(6), .DEPTH(64), .MEM_FILE(STEM_BIAS_FILE)) u_stem_b (
        .clk(clk_50), .rd_en(stem_b_en), .rd_addr(stem_b_addr), .rd_data(stem_b_data)
    );

    stem_top #(
        .DATA_W(DATA_W), .ACC_W(ACC_W),
        .IMG_W(32), .CIN(3), .COUT(64),
        .M_FIXED(STEM_M_FIXED), .SHIFT(STEM_SHIFT)
    ) u_stem (
        .clk(clk_50), .reset(reset), .start(stem_start),

        .image_rd_addr0(stem_img_addr0),
        .image_rd_addr1(stem_img_addr1),
        .image_rd_addr2(stem_img_addr2),
        .image_rd_addr3(stem_img_addr3),
        .image_rd_en0(stem_img_en0),
        .image_rd_en1(stem_img_en1),
        .image_rd_en2(stem_img_en2),
        .image_rd_en3(stem_img_en3),
        .image_rd_data0(stem_img_data0),
        .image_rd_data1(stem_img_data1),
        .image_rd_data2(stem_img_data2),
        .image_rd_data3(stem_img_data3),

        .weight_rd_addr0(stem_w_addr0),
        .weight_rd_addr1(stem_w_addr1),
        .weight_rd_addr2(stem_w_addr2),
        .weight_rd_addr3(stem_w_addr3),
        .weight_rd_en0(stem_w_en0),
        .weight_rd_en1(stem_w_en1),
        .weight_rd_en2(stem_w_en2),
        .weight_rd_en3(stem_w_en3),
        .weight_rd_data0(stem_w_data0),
        .weight_rd_data1(stem_w_data1),
        .weight_rd_data2(stem_w_data2),
        .weight_rd_data3(stem_w_data3),

        .bias_rd_addr(stem_b_addr),
        .bias_rd_en(stem_b_en),
        .bias_rd_data(stem_b_data),

        .output_wr_addr(stem_o_addr),
        .output_wr_data(stem_o_data),
        .output_wr_en(stem_o_en),
        .busy(), .done(stem_done)
    );

    // ------------------------------------------------------------
    // DW instantiation helper
    // ------------------------------------------------------------

    // DW1 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(64),.MEM_FILE(DW1_BIAS_FILE)) u_dw1_b(
        .clk(clk_50),.rd_en(dw1_b_en),.rd_addr(dw1_b_addr),.rd_data(dw1_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(32),.OUT_W(32),
        .CHANNELS(64),.STRIDE(1),
        .M_FIXED(DW1_M_FIXED),.SHIFT(DW1_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw1 (
        .clk(clk_50),.reset(reset),.start(dw1_start),
        .busy(),.done(dw1_done),

        .input_addr0(dw1_in_addr0),.input_addr1(dw1_in_addr1),
        .input_addr2(dw1_in_addr2),.input_addr3(dw1_in_addr3),
        .input_rd_en0(dw1_in_en0),.input_rd_en1(dw1_in_en1),
        .input_rd_en2(dw1_in_en2),.input_rd_en3(dw1_in_en3),
        .input_rd_data0(dw1_in_data0),.input_rd_data1(dw1_in_data1),
        .input_rd_data2(dw1_in_data2),.input_rd_data3(dw1_in_data3),

        .weight_addr0(dw1_w_addr0),.weight_addr1(dw1_w_addr1),
        .weight_addr2(dw1_w_addr2),.weight_addr3(dw1_w_addr3),
        .weight_rd_en0(dw1_w_en0),.weight_rd_en1(dw1_w_en1),
        .weight_rd_en2(dw1_w_en2),.weight_rd_en3(dw1_w_en3),
        .weight_rd_data0(dw1_w_data0),.weight_rd_data1(dw1_w_data1),
        .weight_rd_data2(dw1_w_data2),.weight_rd_data3(dw1_w_data3),

        .bias_addr(dw1_b_addr),.bias_rd_en(dw1_b_en),
        .bias_rd_data(dw1_b_data),
        .output_addr(dw1_out_addr),.output_wr_en(dw1_out_en),
        .output_wr_data(dw1_out_data)
    );

    // DW2 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(64),.MEM_FILE(DW2_BIAS_FILE)) u_dw2_b(
        .clk(clk_50),.rd_en(dw2_b_en),.rd_addr(dw2_b_addr),.rd_data(dw2_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(32),.OUT_W(16),
        .CHANNELS(64),.STRIDE(2),
        .M_FIXED(DW2_M_FIXED),.SHIFT(DW2_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw2 (
        .clk(clk_50),.reset(reset),.start(dw2_start),
        .busy(),.done(dw2_done),

        .input_addr0(dw2_in_addr0),.input_addr1(dw2_in_addr1),
        .input_addr2(dw2_in_addr2),.input_addr3(dw2_in_addr3),
        .input_rd_en0(dw2_in_en0),.input_rd_en1(dw2_in_en1),
        .input_rd_en2(dw2_in_en2),.input_rd_en3(dw2_in_en3),
        .input_rd_data0(dw2_in_data0),.input_rd_data1(dw2_in_data1),
        .input_rd_data2(dw2_in_data2),.input_rd_data3(dw2_in_data3),

        .weight_addr0(dw2_w_addr0),.weight_addr1(dw2_w_addr1),
        .weight_addr2(dw2_w_addr2),.weight_addr3(dw2_w_addr3),
        .weight_rd_en0(dw2_w_en0),.weight_rd_en1(dw2_w_en1),
        .weight_rd_en2(dw2_w_en2),.weight_rd_en3(dw2_w_en3),
        .weight_rd_data0(dw2_w_data0),.weight_rd_data1(dw2_w_data1),
        .weight_rd_data2(dw2_w_data2),.weight_rd_data3(dw2_w_data3),

        .bias_addr(dw2_b_addr),.bias_rd_en(dw2_b_en),
        .bias_rd_data(dw2_b_data),
        .output_addr(dw2_out_addr),.output_wr_en(dw2_out_en),
        .output_wr_data(dw2_out_data)
    );

    // DW3 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(128),.MEM_FILE(DW3_BIAS_FILE)) u_dw3_b(
        .clk(clk_50),.rd_en(dw3_b_en),.rd_addr(dw3_b_addr),.rd_data(dw3_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(16),.OUT_W(16),
        .CHANNELS(128),.STRIDE(1),
        .M_FIXED(DW3_M_FIXED),.SHIFT(DW3_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw3 (
        .clk(clk_50),.reset(reset),.start(dw3_start),
        .busy(),.done(dw3_done),

        .input_addr0(dw3_in_addr0),.input_addr1(dw3_in_addr1),
        .input_addr2(dw3_in_addr2),.input_addr3(dw3_in_addr3),
        .input_rd_en0(dw3_in_en0),.input_rd_en1(dw3_in_en1),
        .input_rd_en2(dw3_in_en2),.input_rd_en3(dw3_in_en3),
        .input_rd_data0(dw3_in_data0),.input_rd_data1(dw3_in_data1),
        .input_rd_data2(dw3_in_data2),.input_rd_data3(dw3_in_data3),

        .weight_addr0(dw3_w_addr0),.weight_addr1(dw3_w_addr1),
        .weight_addr2(dw3_w_addr2),.weight_addr3(dw3_w_addr3),
        .weight_rd_en0(dw3_w_en0),.weight_rd_en1(dw3_w_en1),
        .weight_rd_en2(dw3_w_en2),.weight_rd_en3(dw3_w_en3),
        .weight_rd_data0(dw3_w_data0),.weight_rd_data1(dw3_w_data1),
        .weight_rd_data2(dw3_w_data2),.weight_rd_data3(dw3_w_data3),

        .bias_addr(dw3_b_addr),.bias_rd_en(dw3_b_en),
        .bias_rd_data(dw3_b_data),
        .output_addr(dw3_out_addr),.output_wr_en(dw3_out_en),
        .output_wr_data(dw3_out_data)
    );

    // DW4 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(128),.MEM_FILE(DW4_BIAS_FILE)) u_dw4_b(
        .clk(clk_50),.rd_en(dw4_b_en),.rd_addr(dw4_b_addr),.rd_data(dw4_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(16),.OUT_W(8),
        .CHANNELS(128),.STRIDE(2),
        .M_FIXED(DW4_M_FIXED),.SHIFT(DW4_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw4 (
        .clk(clk_50),.reset(reset),.start(dw4_start),
        .busy(),.done(dw4_done),

        .input_addr0(dw4_in_addr0),.input_addr1(dw4_in_addr1),
        .input_addr2(dw4_in_addr2),.input_addr3(dw4_in_addr3),
        .input_rd_en0(dw4_in_en0),.input_rd_en1(dw4_in_en1),
        .input_rd_en2(dw4_in_en2),.input_rd_en3(dw4_in_en3),
        .input_rd_data0(dw4_in_data0),.input_rd_data1(dw4_in_data1),
        .input_rd_data2(dw4_in_data2),.input_rd_data3(dw4_in_data3),

        .weight_addr0(dw4_w_addr0),.weight_addr1(dw4_w_addr1),
        .weight_addr2(dw4_w_addr2),.weight_addr3(dw4_w_addr3),
        .weight_rd_en0(dw4_w_en0),.weight_rd_en1(dw4_w_en1),
        .weight_rd_en2(dw4_w_en2),.weight_rd_en3(dw4_w_en3),
        .weight_rd_data0(dw4_w_data0),.weight_rd_data1(dw4_w_data1),
        .weight_rd_data2(dw4_w_data2),.weight_rd_data3(dw4_w_data3),

        .bias_addr(dw4_b_addr),.bias_rd_en(dw4_b_en),
        .bias_rd_data(dw4_b_data),
        .output_addr(dw4_out_addr),.output_wr_en(dw4_out_en),
        .output_wr_data(dw4_out_data)
    );

    // DW5 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(DW5_BIAS_FILE)) u_dw5_b(
        .clk(clk_50),.rd_en(dw5_b_en),.rd_addr(dw5_b_addr),.rd_data(dw5_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .CHANNELS(256),.STRIDE(1),
        .M_FIXED(DW5_M_FIXED),.SHIFT(DW5_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw5 (
        .clk(clk_50),.reset(reset),.start(dw5_start),
        .busy(),.done(dw5_done),

        .input_addr0(dw5_in_addr0),.input_addr1(dw5_in_addr1),
        .input_addr2(dw5_in_addr2),.input_addr3(dw5_in_addr3),
        .input_rd_en0(dw5_in_en0),.input_rd_en1(dw5_in_en1),
        .input_rd_en2(dw5_in_en2),.input_rd_en3(dw5_in_en3),
        .input_rd_data0(dw5_in_data0),.input_rd_data1(dw5_in_data1),
        .input_rd_data2(dw5_in_data2),.input_rd_data3(dw5_in_data3),

        .weight_addr0(dw5_w_addr0),.weight_addr1(dw5_w_addr1),
        .weight_addr2(dw5_w_addr2),.weight_addr3(dw5_w_addr3),
        .weight_rd_en0(dw5_w_en0),.weight_rd_en1(dw5_w_en1),
        .weight_rd_en2(dw5_w_en2),.weight_rd_en3(dw5_w_en3),
        .weight_rd_data0(dw5_w_data0),.weight_rd_data1(dw5_w_data1),
        .weight_rd_data2(dw5_w_data2),.weight_rd_data3(dw5_w_data3),

        .bias_addr(dw5_b_addr),.bias_rd_en(dw5_b_en),
        .bias_rd_data(dw5_b_data),
        .output_addr(dw5_out_addr),.output_wr_en(dw5_out_en),
        .output_wr_data(dw5_out_data)
    );

    // DW6 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(DW6_BIAS_FILE)) u_dw6_b(
        .clk(clk_50),.rd_en(dw6_b_en),.rd_addr(dw6_b_addr),.rd_data(dw6_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .CHANNELS(256),.STRIDE(1),
        .M_FIXED(DW6_M_FIXED),.SHIFT(DW6_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw6 (
        .clk(clk_50),.reset(reset),.start(dw6_start),
        .busy(),.done(dw6_done),

        .input_addr0(dw6_in_addr0),.input_addr1(dw6_in_addr1),
        .input_addr2(dw6_in_addr2),.input_addr3(dw6_in_addr3),
        .input_rd_en0(dw6_in_en0),.input_rd_en1(dw6_in_en1),
        .input_rd_en2(dw6_in_en2),.input_rd_en3(dw6_in_en3),
        .input_rd_data0(dw6_in_data0),.input_rd_data1(dw6_in_data1),
        .input_rd_data2(dw6_in_data2),.input_rd_data3(dw6_in_data3),

        .weight_addr0(dw6_w_addr0),.weight_addr1(dw6_w_addr1),
        .weight_addr2(dw6_w_addr2),.weight_addr3(dw6_w_addr3),
        .weight_rd_en0(dw6_w_en0),.weight_rd_en1(dw6_w_en1),
        .weight_rd_en2(dw6_w_en2),.weight_rd_en3(dw6_w_en3),
        .weight_rd_data0(dw6_w_data0),.weight_rd_data1(dw6_w_data1),
        .weight_rd_data2(dw6_w_data2),.weight_rd_data3(dw6_w_data3),

        .bias_addr(dw6_b_addr),.bias_rd_en(dw6_b_en),
        .bias_rd_data(dw6_b_data),
        .output_addr(dw6_out_addr),.output_wr_en(dw6_out_en),
        .output_wr_data(dw6_out_data)
    );

    // DW7 - 4 MAC/cycle: four input BRAM reads + four weight ROM reads



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(DW7_BIAS_FILE)) u_dw7_b(
        .clk(clk_50),.rd_en(dw7_b_en),.rd_addr(dw7_b_addr),.rd_data(dw7_b_data));

    dw1_top #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .CHANNELS(256),.STRIDE(1),
        .M_FIXED(DW7_M_FIXED),.SHIFT(DW7_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw7 (
        .clk(clk_50),.reset(reset),.start(dw7_start),
        .busy(),.done(dw7_done),

        .input_addr0(dw7_in_addr0),.input_addr1(dw7_in_addr1),
        .input_addr2(dw7_in_addr2),.input_addr3(dw7_in_addr3),
        .input_rd_en0(dw7_in_en0),.input_rd_en1(dw7_in_en1),
        .input_rd_en2(dw7_in_en2),.input_rd_en3(dw7_in_en3),
        .input_rd_data0(dw7_in_data0),.input_rd_data1(dw7_in_data1),
        .input_rd_data2(dw7_in_data2),.input_rd_data3(dw7_in_data3),

        .weight_addr0(dw7_w_addr0),.weight_addr1(dw7_w_addr1),
        .weight_addr2(dw7_w_addr2),.weight_addr3(dw7_w_addr3),
        .weight_rd_en0(dw7_w_en0),.weight_rd_en1(dw7_w_en1),
        .weight_rd_en2(dw7_w_en2),.weight_rd_en3(dw7_w_en3),
        .weight_rd_data0(dw7_w_data0),.weight_rd_data1(dw7_w_data1),
        .weight_rd_data2(dw7_w_data2),.weight_rd_data3(dw7_w_data3),

        .bias_addr(dw7_b_addr),.bias_rd_en(dw7_b_en),
        .bias_rd_data(dw7_b_data),
        .output_addr(dw7_out_addr),.output_wr_en(dw7_out_en),
        .output_wr_data(dw7_out_data)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(64),.MEM_FILE(PW1_BIAS_FILE)) u_pw1_b(
        .clk(clk_50),.rd_en(pw1_b_en),.rd_addr(pw1_b_addr),.rd_data(pw1_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(32),.OUT_W(32),
        .IN_CHANNELS(64),.OUT_CHANNELS(64),
        .M_FIXED(PW1_M_FIXED),.SHIFT(PW1_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw1 (
        .clk(clk_50),.reset(reset),.start(pw1_start),
        .input_addr0(pw1_in_addr0),.input_addr1(pw1_in_addr1),
        .input_addr2(pw1_in_addr2),.input_addr3(pw1_in_addr3),
        .input_rd_en(pw1_in_en),
        .input_rd_data0(pw1_in_data0),.input_rd_data1(pw1_in_data1),
        .input_rd_data2(pw1_in_data2),.input_rd_data3(pw1_in_data3),
        .weight_addr0(pw1_w_addr0),.weight_addr1(pw1_w_addr1),
        .weight_addr2(pw1_w_addr2),.weight_addr3(pw1_w_addr3),
        .weight_rd_en(pw1_w_en),
        .weight_rd_data0(pw1_w_data0),.weight_rd_data1(pw1_w_data1),
        .weight_rd_data2(pw1_w_data2),.weight_rd_data3(pw1_w_data3),
        .bias_addr(pw1_b_addr),.bias_rd_en(pw1_b_en),
        .bias_rd_data(pw1_b_data),
        .output_addr(pw1_out_addr),.output_wr_en(pw1_out_en),
        .output_wr_data(pw1_out_data),
        .busy(),.done(pw1_done)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(128),.MEM_FILE(PW2_BIAS_FILE)) u_pw2_b(
        .clk(clk_50),.rd_en(pw2_b_en),.rd_addr(pw2_b_addr),.rd_data(pw2_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(16),.OUT_W(16),
        .IN_CHANNELS(64),.OUT_CHANNELS(128),
        .M_FIXED(PW2_M_FIXED),.SHIFT(PW2_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw2 (
        .clk(clk_50),.reset(reset),.start(pw2_start),
        .input_addr0(pw2_in_addr0),.input_addr1(pw2_in_addr1),
        .input_addr2(pw2_in_addr2),.input_addr3(pw2_in_addr3),
        .input_rd_en(pw2_in_en),
        .input_rd_data0(pw2_in_data0),.input_rd_data1(pw2_in_data1),
        .input_rd_data2(pw2_in_data2),.input_rd_data3(pw2_in_data3),
        .weight_addr0(pw2_w_addr0),.weight_addr1(pw2_w_addr1),
        .weight_addr2(pw2_w_addr2),.weight_addr3(pw2_w_addr3),
        .weight_rd_en(pw2_w_en),
        .weight_rd_data0(pw2_w_data0),.weight_rd_data1(pw2_w_data1),
        .weight_rd_data2(pw2_w_data2),.weight_rd_data3(pw2_w_data3),
        .bias_addr(pw2_b_addr),.bias_rd_en(pw2_b_en),
        .bias_rd_data(pw2_b_data),
        .output_addr(pw2_out_addr),.output_wr_en(pw2_out_en),
        .output_wr_data(pw2_out_data),
        .busy(),.done(pw2_done)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(128),.MEM_FILE(PW3_BIAS_FILE)) u_pw3_b(
        .clk(clk_50),.rd_en(pw3_b_en),.rd_addr(pw3_b_addr),.rd_data(pw3_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(16),.OUT_W(16),
        .IN_CHANNELS(128),.OUT_CHANNELS(128),
        .M_FIXED(PW3_M_FIXED),.SHIFT(PW3_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw3 (
        .clk(clk_50),.reset(reset),.start(pw3_start),
        .input_addr0(pw3_in_addr0),.input_addr1(pw3_in_addr1),
        .input_addr2(pw3_in_addr2),.input_addr3(pw3_in_addr3),
        .input_rd_en(pw3_in_en),
        .input_rd_data0(pw3_in_data0),.input_rd_data1(pw3_in_data1),
        .input_rd_data2(pw3_in_data2),.input_rd_data3(pw3_in_data3),
        .weight_addr0(pw3_w_addr0),.weight_addr1(pw3_w_addr1),
        .weight_addr2(pw3_w_addr2),.weight_addr3(pw3_w_addr3),
        .weight_rd_en(pw3_w_en),
        .weight_rd_data0(pw3_w_data0),.weight_rd_data1(pw3_w_data1),
        .weight_rd_data2(pw3_w_data2),.weight_rd_data3(pw3_w_data3),
        .bias_addr(pw3_b_addr),.bias_rd_en(pw3_b_en),
        .bias_rd_data(pw3_b_data),
        .output_addr(pw3_out_addr),.output_wr_en(pw3_out_en),
        .output_wr_data(pw3_out_data),
        .busy(),.done(pw3_done)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(PW4_BIAS_FILE)) u_pw4_b(
        .clk(clk_50),.rd_en(pw4_b_en),.rd_addr(pw4_b_addr),.rd_data(pw4_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .IN_CHANNELS(128),.OUT_CHANNELS(256),
        .M_FIXED(PW4_M_FIXED),.SHIFT(PW4_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw4 (
        .clk(clk_50),.reset(reset),.start(pw4_start),
        .input_addr0(pw4_in_addr0),.input_addr1(pw4_in_addr1),
        .input_addr2(pw4_in_addr2),.input_addr3(pw4_in_addr3),
        .input_rd_en(pw4_in_en),
        .input_rd_data0(pw4_in_data0),.input_rd_data1(pw4_in_data1),
        .input_rd_data2(pw4_in_data2),.input_rd_data3(pw4_in_data3),
        .weight_addr0(pw4_w_addr0),.weight_addr1(pw4_w_addr1),
        .weight_addr2(pw4_w_addr2),.weight_addr3(pw4_w_addr3),
        .weight_rd_en(pw4_w_en),
        .weight_rd_data0(pw4_w_data0),.weight_rd_data1(pw4_w_data1),
        .weight_rd_data2(pw4_w_data2),.weight_rd_data3(pw4_w_data3),
        .bias_addr(pw4_b_addr),.bias_rd_en(pw4_b_en),
        .bias_rd_data(pw4_b_data),
        .output_addr(pw4_out_addr),.output_wr_en(pw4_out_en),
        .output_wr_data(pw4_out_data),
        .busy(),.done(pw4_done)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(PW5_BIAS_FILE)) u_pw5_b(
        .clk(clk_50),.rd_en(pw5_b_en),.rd_addr(pw5_b_addr),.rd_data(pw5_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .IN_CHANNELS(256),.OUT_CHANNELS(256),
        .M_FIXED(PW5_M_FIXED),.SHIFT(PW5_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw5 (
        .clk(clk_50),.reset(reset),.start(pw5_start),
        .input_addr0(pw5_in_addr0),.input_addr1(pw5_in_addr1),
        .input_addr2(pw5_in_addr2),.input_addr3(pw5_in_addr3),
        .input_rd_en(pw5_in_en),
        .input_rd_data0(pw5_in_data0),.input_rd_data1(pw5_in_data1),
        .input_rd_data2(pw5_in_data2),.input_rd_data3(pw5_in_data3),
        .weight_addr0(pw5_w_addr0),.weight_addr1(pw5_w_addr1),
        .weight_addr2(pw5_w_addr2),.weight_addr3(pw5_w_addr3),
        .weight_rd_en(pw5_w_en),
        .weight_rd_data0(pw5_w_data0),.weight_rd_data1(pw5_w_data1),
        .weight_rd_data2(pw5_w_data2),.weight_rd_data3(pw5_w_data3),
        .bias_addr(pw5_b_addr),.bias_rd_en(pw5_b_en),
        .bias_rd_data(pw5_b_data),
        .output_addr(pw5_out_addr),.output_wr_en(pw5_out_en),
        .output_wr_data(pw5_out_data),
        .busy(),.done(pw5_done)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(PW6_BIAS_FILE)) u_pw6_b(
        .clk(clk_50),.rd_en(pw6_b_en),.rd_addr(pw6_b_addr),.rd_data(pw6_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .IN_CHANNELS(256),.OUT_CHANNELS(256),
        .M_FIXED(PW6_M_FIXED),.SHIFT(PW6_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw6 (
        .clk(clk_50),.reset(reset),.start(pw6_start),
        .input_addr0(pw6_in_addr0),.input_addr1(pw6_in_addr1),
        .input_addr2(pw6_in_addr2),.input_addr3(pw6_in_addr3),
        .input_rd_en(pw6_in_en),
        .input_rd_data0(pw6_in_data0),.input_rd_data1(pw6_in_data1),
        .input_rd_data2(pw6_in_data2),.input_rd_data3(pw6_in_data3),
        .weight_addr0(pw6_w_addr0),.weight_addr1(pw6_w_addr1),
        .weight_addr2(pw6_w_addr2),.weight_addr3(pw6_w_addr3),
        .weight_rd_en(pw6_w_en),
        .weight_rd_data0(pw6_w_data0),.weight_rd_data1(pw6_w_data1),
        .weight_rd_data2(pw6_w_data2),.weight_rd_data3(pw6_w_data3),
        .bias_addr(pw6_b_addr),.bias_rd_en(pw6_b_en),
        .bias_rd_data(pw6_b_data),
        .output_addr(pw6_out_addr),.output_wr_en(pw6_out_en),
        .output_wr_data(pw6_out_data),
        .busy(),.done(pw6_done)
    );



bias_rom #(.ACC_W(ACC_W),.ADDR_W(8),.DEPTH(256),.MEM_FILE(PW7_BIAS_FILE)) u_pw7_b(
        .clk(clk_50),.rd_en(pw7_b_en),.rd_addr(pw7_b_addr),.rd_data(pw7_b_data));
    pw1_top_4mac #(
        .DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(8),.OUT_W(8),
        .IN_CHANNELS(256),.OUT_CHANNELS(256),
        .M_FIXED(PW7_M_FIXED),.SHIFT(PW7_SHIFT),
        .DEBUG_ONE_PIXEL(0)
    ) u_pw7 (
        .clk(clk_50),.reset(reset),.start(pw7_start),
        .input_addr0(pw7_in_addr0),.input_addr1(pw7_in_addr1),
        .input_addr2(pw7_in_addr2),.input_addr3(pw7_in_addr3),
        .input_rd_en(pw7_in_en),
        .input_rd_data0(pw7_in_data0),.input_rd_data1(pw7_in_data1),
        .input_rd_data2(pw7_in_data2),.input_rd_data3(pw7_in_data3),
        .weight_addr0(pw7_w_addr0),.weight_addr1(pw7_w_addr1),
        .weight_addr2(pw7_w_addr2),.weight_addr3(pw7_w_addr3),
        .weight_rd_en(pw7_w_en),
        .weight_rd_data0(pw7_w_data0),.weight_rd_data1(pw7_w_data1),
        .weight_rd_data2(pw7_w_data2),.weight_rd_data3(pw7_w_data3),
        .bias_addr(pw7_b_addr),.bias_rd_en(pw7_b_en),
        .bias_rd_data(pw7_b_data),
        .output_addr(pw7_out_addr),.output_wr_en(pw7_out_en),
        .output_wr_data(pw7_out_data),
        .busy(),.done(pw7_done)
    );


    // ------------------------------------------------------------
    // GAP
    // ------------------------------------------------------------
    assign gap_in_data = act_rd_data0;

    global_average_pool #(
        .DATA_W(DATA_W), .ACC_W(ACC_W),
        .CHANNELS(256), .PIXELS(64)
    ) u_gap (
        .clk(clk_50), .reset(reset), .start(gap_start),
        .input_addr(gap_in_addr), .input_rd_en(gap_in_en),
        .input_rd_data(gap_in_data),
        .output_addr(gap_output_addr), .output_data(gap_output_data),
        .output_valid(gap_output_valid),
        .busy(), .done(gap_done_i)
    );

    assign gap_done = gap_done_i;

    // Store GAP outputs before starting FC.
    reg signed [ACC_W-1:0] gap_feature_mem [0:255];
    always @(posedge clk_50) begin
        if (reset) begin
            // FC starts only after GAP done, so clearing is not required.
        end else if (gap_output_valid) begin
            gap_feature_mem[gap_output_addr] <= gap_output_data;
        end
    end

    wire [15:0] fc_input_addr;
    wire fc_input_en;
   wire signed [ACC_W-1:0] fc_input_data;

assign fc_input_data = gap_feature_mem[fc_input_addr[7:0]];
    wire [3:0] fc_bias_addr;
    wire fc_bias_en;
    wire signed [ACC_W-1:0] fc_bias_data;
bias_rom #(
        .ACC_W(ACC_W), .ADDR_W(4), .DEPTH(10), .MEM_FILE(FC_BIAS_FILE)
    ) u_fc_b (
        .clk(clk_50), .rd_en(fc_bias_en),
        .rd_addr(fc_bias_addr), .rd_data(fc_bias_data)
    );

    fc #(
        .DATA_W(DATA_W), .ACC_W(ACC_W),
        .IN_FEATURES(256), .OUT_CLASSES(10),
        .M_FIXED(FC_M_FIXED), .SHIFT(FC_SHIFT)
    ) u_fc (
        .clk(clk_50), .reset(reset), .start(fc_start),
        .input_addr(fc_input_addr), .input_rd_en(fc_input_en),
        .input_data(fc_input_data),
        .weight_addr(fc_weight_addr), .weight_rd_en(fc_weight_en),
        .weight_data(fc_weight_data),
        .bias_addr(fc_bias_addr), .bias_rd_en(fc_bias_en),
        .bias_data(fc_bias_data),
        .output_addr(fc_output_addr), .output_data(fc_output_data),
        .output_valid(fc_output_valid), .busy(), .done(fc_done_i)
    );

    assign fc_done = fc_done_i;

    // ------------------------------------------------------------
    // Final argmax
    // ------------------------------------------------------------
    reg signed [ACC_W-1:0] best_score;
    reg [3:0] best_class;
    reg argmax_active;

    always @(posedge clk_50) begin
        if (reset) begin
            best_score <= {1'b1,{(ACC_W-1){1'b0}}};
            best_class <= 4'd0;
            argmax_active <= 1'b0;
            predicted_class <= 4'd0;
        end else begin
            if (fc_start) begin
                best_score <= {1'b1,{(ACC_W-1){1'b0}}};
                best_class <= 4'd0;
                argmax_active <= 1'b1;
            end

            if (fc_output_valid && argmax_active) begin
                if (fc_output_addr == 4'd0) begin
                    best_score <= fc_output_data;
                    best_class <= 4'd0;
                end else if (fc_output_data > best_score) begin
                    best_score <= fc_output_data;
                    best_class <= fc_output_addr;
                end
            end

            if (fc_done_i) begin
                predicted_class <= best_class;
                argmax_active <= 1'b0;
            end
        end
    end

endmodule