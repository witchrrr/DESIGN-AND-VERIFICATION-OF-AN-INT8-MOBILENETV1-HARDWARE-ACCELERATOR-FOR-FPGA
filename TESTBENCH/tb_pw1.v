`timescale 1ns/1ps
module tb_pw1_4mac;
    localparam IMG_W = 32, OUT_W = 32, IN_CH = 64, OUT_CH = 64;

    reg clk = 0;
    reg reset = 1;
    reg start = 0;
    wire busy, done;

    wire [15:0] input_addr0, input_addr1, input_addr2, input_addr3;
    wire input_rd_en;
    wire signed [7:0] input_rd_data0, input_rd_data1, input_rd_data2, input_rd_data3;

    wire [15:0] weight_addr0, weight_addr1, weight_addr2, weight_addr3;
    wire weight_rd_en;
    wire signed [7:0] weight_rd_data0, weight_rd_data1, weight_rd_data2, weight_rd_data3;

    wire [7:0] bias_addr; wire bias_rd_en;
    wire signed [31:0] bias_rd_data;
    wire [15:0] output_addr; wire output_wr_en;
    wire signed [7:0] output_wr_data;

    always #5 clk = ~clk;

    pw1_top_4mac #(.DATA_W(8), .ACC_W(32), .IMG_W(IMG_W), .OUT_W(OUT_W),
                   .IN_CHANNELS(IN_CH), .OUT_CHANNELS(OUT_CH),
                   .M_FIXED(32'sd509507828), .SHIFT(37),
                   .DEBUG_ONE_PIXEL(0)) dut (
        .clk(clk), .reset(reset), .start(start), .busy(busy), .done(done),
        .input_addr0(input_addr0), .input_addr1(input_addr1),
        .input_addr2(input_addr2), .input_addr3(input_addr3),
        .input_rd_en(input_rd_en),
        .input_rd_data0(input_rd_data0), .input_rd_data1(input_rd_data1),
        .input_rd_data2(input_rd_data2), .input_rd_data3(input_rd_data3),
        .weight_addr0(weight_addr0), .weight_addr1(weight_addr1),
        .weight_addr2(weight_addr2), .weight_addr3(weight_addr3),
        .weight_rd_en(weight_rd_en),
        .weight_rd_data0(weight_rd_data0), .weight_rd_data1(weight_rd_data1),
        .weight_rd_data2(weight_rd_data2), .weight_rd_data3(weight_rd_data3),
        .bias_addr(bias_addr), .bias_rd_en(bias_rd_en), .bias_rd_data(bias_rd_data),
        .output_addr(output_addr), .output_wr_en(output_wr_en), .output_wr_data(output_wr_data)
    );

    test_ram #(.DATA_W(8), .DEPTH(IN_CH*IMG_W*IMG_W), .MEM_FILE("dw1_out_for_pw1.mem")) u_in0(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(input_rd_en), .rd_addr(input_addr0), .rd_data(input_rd_data0));
    test_ram #(.DATA_W(8), .DEPTH(IN_CH*IMG_W*IMG_W), .MEM_FILE("dw1_out_for_pw1.mem")) u_in1(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(input_rd_en), .rd_addr(input_addr1), .rd_data(input_rd_data1));
    test_ram #(.DATA_W(8), .DEPTH(IN_CH*IMG_W*IMG_W), .MEM_FILE("dw1_out_for_pw1.mem")) u_in2(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(input_rd_en), .rd_addr(input_addr2), .rd_data(input_rd_data2));
    test_ram #(.DATA_W(8), .DEPTH(IN_CH*IMG_W*IMG_W), .MEM_FILE("dw1_out_for_pw1.mem")) u_in3(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(input_rd_en), .rd_addr(input_addr3), .rd_data(input_rd_data3));

    test_ram #(.DATA_W(8), .DEPTH(OUT_CH*IN_CH), .MEM_FILE("pw1_weights.mem")) u_w0(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(weight_rd_en), .rd_addr(weight_addr0), .rd_data(weight_rd_data0));
    test_ram #(.DATA_W(8), .DEPTH(OUT_CH*IN_CH), .MEM_FILE("pw1_weights.mem")) u_w1(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(weight_rd_en), .rd_addr(weight_addr1), .rd_data(weight_rd_data1));
    test_ram #(.DATA_W(8), .DEPTH(OUT_CH*IN_CH), .MEM_FILE("pw1_weights.mem")) u_w2(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(weight_rd_en), .rd_addr(weight_addr2), .rd_data(weight_rd_data2));
    test_ram #(.DATA_W(8), .DEPTH(OUT_CH*IN_CH), .MEM_FILE("pw1_weights.mem")) u_w3(
        .clk(clk), .wr_en(1'b0), .wr_addr(16'd0), .wr_data(8'sd0),
        .rd_en(weight_rd_en), .rd_addr(weight_addr3), .rd_data(weight_rd_data3));

    test_ram #(.DATA_W(32), .DEPTH(OUT_CH), .MEM_FILE("pw1_bias.mem")) u_bias(
        .clk(clk), .wr_en(1'b0), .wr_addr(8'd0), .wr_data(32'sd0),
        .rd_en(bias_rd_en), .rd_addr(bias_addr), .rd_data(bias_rd_data));

    reg signed [7:0] captured [0:65535];
    integer j;
    initial for (j=0;j<65536;j=j+1) captured[j] = 8'sbx;
    always @(posedge clk) begin
        if (output_wr_en) captured[output_addr] <= output_wr_data;
    end

    integer i, f;
    initial begin
        #12; reset = 0; #10;
        start = 1; @(posedge clk); #1; start = 0;
        wait(done);
        @(posedge clk); #1;
        $display("4-MAC PW1 run complete. Dumping output...");
        f = $fopen("rtl_output_pw1_4mac.txt", "w");
        for (i = 0; i < 65536; i = i + 1)
            $fdisplay(f, "%0d", $signed(captured[i]));
        $fclose(f);
        $display("Wrote rtl_output_pw1_4mac.txt");
        $finish;
    end
    initial begin
        #300_000_000;
        $display("TIMEOUT");
        $finish;
    end
endmodule