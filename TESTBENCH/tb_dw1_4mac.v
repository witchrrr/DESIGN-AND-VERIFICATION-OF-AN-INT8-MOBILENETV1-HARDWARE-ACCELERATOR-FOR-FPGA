`timescale 1ns/1ps
// ============================================================
// TESTBENCH: DW1 ALONE
//
// Preloads region0 directly with the golden STEM output, runs
// ONLY DW1, and compares region1 against golden dw1_output.mem.
// PW1 is not instantiated at all -- this isolates DW1 completely,
// so a mismatch here can only be a DW1 (or shared memory) bug,
// never a PW1 bug leaking backward.
//
// Edit the file paths / M_FIXED / SHIFT below to match your
// project, same as tb_dw1_pw1.v.
// ============================================================

module tb_dw1_only;

    localparam DATA_W = 8;
    localparam ACC_W  = 32;
    localparam IMG_W  = 32;
    localparam CHANNELS = 64;
    localparam PIXELS   = IMG_W*IMG_W;
    localparam ACT_DEPTH = CHANNELS*PIXELS;

    localparam STEM_OUTPUT_GOLDEN = "D:/mobilenetv1_fpga/fpga_mem/golden_layers/stem_output.mem";
    localparam DW1_WEIGHTS_FILE   = "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw1_weights.mem";
    localparam DW1_BIAS_FILE      = "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw1_bias.mem";
    localparam DW1_OUTPUT_GOLDEN  = "D:/mobilenetv1_fpga/fpga_mem/golden_layers/dw1_output.mem";

    localparam signed [31:0] DW1_M_FIXED = 32'sd1434601013;
    localparam integer       DW1_SHIFT   = 36;

    reg clk = 0;
    reg reset = 1;
    always #5 clk = ~clk;

    // ---- Activation memory: region0 (input) / region1 (output) ----
    reg               act_wr_en;
    reg  [15:0]       act_wr_addr;
    reg  signed [DATA_W-1:0] act_wr_data;
    reg               act_wr_region;

    reg  [3:0]        act_rd_en;
    reg  [15:0]       act_rd_addr0, act_rd_addr1, act_rd_addr2, act_rd_addr3;
    reg               act_rd_region;
    wire signed [DATA_W-1:0] act_rd_data0, act_rd_data1, act_rd_data2, act_rd_data3;

    reg [5:0] act_w;

    function automatic [1:0] activation_bank;
        input [15:0] addr;
        input [5:0]  w;
        reg [15:0] ch, x, y;
        begin
            ch = addr[15:10];
            y  = addr[9:5];
            x  = addr[4:0];
            activation_bank = ch[1:0] + x[1:0] - y[1:0];
        end
    endfunction

    wire [1:0] act_rd_bank0 = activation_bank(act_rd_addr0, act_w);
    wire [1:0] act_rd_bank1 = activation_bank(act_rd_addr1, act_w);
    wire [1:0] act_rd_bank2 = activation_bank(act_rd_addr2, act_w);
    wire [1:0] act_rd_bank3 = activation_bank(act_rd_addr3, act_w);
    wire [1:0] act_wr_bank  = activation_bank(act_wr_addr, act_w);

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

    activation_bram_4bank #(.DATA_W(DATA_W), .DEPTH(ACT_DEPTH)) u_act_r0 (
        .clk(clk),
        .wr_en(r0_wr_en), .wr_bank(act_wr_bank), .wr_addr({2'b00,act_wr_local}), .wr_data(act_wr_data),
        .rd_en0(r0_rd_en[0]), .rd_bank0(act_rd_bank0), .rd_addr0({2'b00,act_rd_local0}), .rd_data0(r0_d0),
        .rd_en1(r0_rd_en[1]), .rd_bank1(act_rd_bank1), .rd_addr1({2'b00,act_rd_local1}), .rd_data1(r0_d1),
        .rd_en2(r0_rd_en[2]), .rd_bank2(act_rd_bank2), .rd_addr2({2'b00,act_rd_local2}), .rd_data2(r0_d2),
        .rd_en3(r0_rd_en[3]), .rd_bank3(act_rd_bank3), .rd_addr3({2'b00,act_rd_local3}), .rd_data3(r0_d3)
    );
    activation_bram_4bank #(.DATA_W(DATA_W), .DEPTH(ACT_DEPTH)) u_act_r1 (
        .clk(clk),
        .wr_en(r1_wr_en), .wr_bank(act_wr_bank), .wr_addr({2'b00,act_wr_local}), .wr_data(act_wr_data),
        .rd_en0(r1_rd_en[0]), .rd_bank0(act_rd_bank0), .rd_addr0({2'b00,act_rd_local0}), .rd_data0(r1_d0),
        .rd_en1(r1_rd_en[1]), .rd_bank1(act_rd_bank1), .rd_addr1({2'b00,act_rd_local1}), .rd_data1(r1_d1),
        .rd_en2(r1_rd_en[2]), .rd_bank2(act_rd_bank2), .rd_addr2({2'b00,act_rd_local2}), .rd_data2(r1_d2),
        .rd_en3(r1_rd_en[3]), .rd_bank3(act_rd_bank3), .rd_addr3({2'b00,act_rd_local3}), .rd_data3(r1_d3)
    );

    reg act_rd_region_q;
    always @(posedge clk) act_rd_region_q <= act_rd_region;
    assign act_rd_data0 = act_rd_region_q ? r1_d0 : r0_d0;
    assign act_rd_data1 = act_rd_region_q ? r1_d1 : r0_d1;
    assign act_rd_data2 = act_rd_region_q ? r1_d2 : r0_d2;
    assign act_rd_data3 = act_rd_region_q ? r1_d3 : r0_d3;

    // ---- DW1 weight/bias ----
    wire [11:0] dw1_w_addr0, dw1_w_addr1, dw1_w_addr2, dw1_w_addr3;
    wire dw1_w_en0, dw1_w_en1, dw1_w_en2, dw1_w_en3;
    wire signed [DATA_W-1:0] dw1_w_data0, dw1_w_data1, dw1_w_data2, dw1_w_data3;

    localparam DW1_WFLAT_DEPTH = 64*12; // 768, padded per-channel layout
    reg [7:0] dw1_wflat [0:DW1_WFLAT_DEPTH-1];
    reg signed [DATA_W-1:0] dw1_w_data0_r, dw1_w_data1_r, dw1_w_data2_r, dw1_w_data3_r;
    initial $readmemh(DW1_WEIGHTS_FILE, dw1_wflat);
    always @(posedge clk) begin
        if (dw1_w_en0) begin
            dw1_w_data0_r <= dw1_wflat[dw1_w_addr0*4 + 0];
            dw1_w_data1_r <= dw1_wflat[dw1_w_addr0*4 + 1];
            dw1_w_data2_r <= dw1_wflat[dw1_w_addr0*4 + 2];
            dw1_w_data3_r <= dw1_wflat[dw1_w_addr0*4 + 3];
        end
    end
    assign dw1_w_data0 = dw1_w_data0_r;
    assign dw1_w_data1 = dw1_w_data1_r;
    assign dw1_w_data2 = dw1_w_data2_r;
    assign dw1_w_data3 = dw1_w_data3_r;

    wire [7:0] dw1_b_addr; wire dw1_b_en; wire signed [ACC_W-1:0] dw1_b_data;
    bias_rom #(.ACC_W(ACC_W), .ADDR_W(8), .DEPTH(64), .MEM_FILE(DW1_BIAS_FILE)) u_dw1_brom (
        .clk(clk), .rd_en(dw1_b_en), .rd_addr(dw1_b_addr), .rd_data(dw1_b_data)
    );

    wire [15:0] dw1_in_addr0,dw1_in_addr1,dw1_in_addr2,dw1_in_addr3;
    wire dw1_in_en0,dw1_in_en1,dw1_in_en2,dw1_in_en3;
    wire [15:0] dw1_out_addr; wire dw1_out_en; wire signed [DATA_W-1:0] dw1_out_data;
    wire dw1_busy, dw1_done;
    reg dw1_start;

    dw1_top #(.DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(IMG_W),.OUT_W(IMG_W),
        .CHANNELS(CHANNELS),.STRIDE(1),.M_FIXED(DW1_M_FIXED),.SHIFT(DW1_SHIFT),
        .DEBUG_ONE_PIXEL(0),.DEBUG_CH(0)
    ) u_dw1 (
        .clk(clk),.reset(reset),.start(dw1_start),.busy(dw1_busy),.done(dw1_done),
        .input_addr0(dw1_in_addr0),.input_addr1(dw1_in_addr1),.input_addr2(dw1_in_addr2),.input_addr3(dw1_in_addr3),
        .input_rd_en0(dw1_in_en0),.input_rd_en1(dw1_in_en1),.input_rd_en2(dw1_in_en2),.input_rd_en3(dw1_in_en3),
        .input_rd_data0(act_rd_data0),.input_rd_data1(act_rd_data1),.input_rd_data2(act_rd_data2),.input_rd_data3(act_rd_data3),
        .weight_addr0(dw1_w_addr0),.weight_addr1(dw1_w_addr1),.weight_addr2(dw1_w_addr2),.weight_addr3(dw1_w_addr3),
        .weight_rd_en0(dw1_w_en0),.weight_rd_en1(dw1_w_en1),.weight_rd_en2(dw1_w_en2),.weight_rd_en3(dw1_w_en3),
        .weight_rd_data0(dw1_w_data0),.weight_rd_data1(dw1_w_data1),.weight_rd_data2(dw1_w_data2),.weight_rd_data3(dw1_w_data3),
        .bias_addr(dw1_b_addr),.bias_rd_en(dw1_b_en),.bias_rd_data(dw1_b_data),
        .output_addr(dw1_out_addr),.output_wr_en(dw1_out_en),.output_wr_data(dw1_out_data)
    );

    // Three phases, one combinational driver each cycle, mode-
    // selected so act_wr_*/act_rd_* each have exactly one driver:
    //   mode 0 = preload region0 from stem_out_mem
    //   mode 1 = DW1 running (reads region0, writes region1)
    //   mode 2 = readback region1 for comparison
    reg [1:0] mode;
    reg [15:0] preload_addr, readback_addr;
    reg signed [7:0] preload_data;

    always @(*) begin
        act_w = 6'd32;
        case (mode)
            2'd0: begin // preload
                act_rd_region = 1'b0; act_wr_region = 1'b0;
                act_rd_en = 4'b0000;
                act_rd_addr0 = 16'd0; act_rd_addr1 = 16'd0; act_rd_addr2 = 16'd0; act_rd_addr3 = 16'd0;
                act_wr_en   = 1'b1;
                act_wr_addr = preload_addr;
                act_wr_data = preload_data;
            end
            2'd1: begin // DW1 running
                act_rd_region = 1'b0; act_wr_region = 1'b1;
                act_rd_en   = {dw1_in_en3,dw1_in_en2,dw1_in_en1,dw1_in_en0};
                act_rd_addr0 = dw1_in_addr0; act_rd_addr1 = dw1_in_addr1;
                act_rd_addr2 = dw1_in_addr2; act_rd_addr3 = dw1_in_addr3;
                act_wr_en   = dw1_out_en;
                act_wr_addr = dw1_out_addr;
                act_wr_data = dw1_out_data;
            end
            default: begin // 2'd2: readback region1
                act_rd_region = 1'b1; act_wr_region = 1'b0;
                act_rd_en   = 4'b0001;
                act_rd_addr0 = readback_addr; act_rd_addr1 = readback_addr;
                act_rd_addr2 = readback_addr; act_rd_addr3 = readback_addr;
                act_wr_en   = 1'b0;
                act_wr_addr = 16'd0;
                act_wr_data = 8'sd0;
            end
        endcase
    end

    reg signed [7:0] stem_out_mem [0:ACT_DEPTH-1];
    reg signed [7:0] dw1_golden   [0:ACT_DEPTH-1];
    reg signed [7:0] dw1_actual   [0:ACT_DEPTH-1];
    integer dw1_write_count [0:ACT_DEPTH-1];

    integer i, errors, first_err_addr, dup_writes, missing_writes;

    always @(posedge clk)
        if (mode == 2'd1 && dw1_out_en) dw1_write_count[dw1_out_addr] <= dw1_write_count[dw1_out_addr] + 1;

    initial begin
        reset = 1; dw1_start = 0; mode = 2'd0;
        preload_addr = 0; preload_data = 0; readback_addr = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) dw1_write_count[i] = 0;

        $readmemh(STEM_OUTPUT_GOLDEN, stem_out_mem);
        $readmemh(DW1_OUTPUT_GOLDEN,  dw1_golden);

        repeat (4) @(posedge clk);
        reset = 0;
        repeat (4) @(posedge clk);

        // ---- Preload region0 directly (bypasses stem RTL entirely) ----
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            preload_addr = i[15:0];
            preload_data = stem_out_mem[i];
            @(posedge clk);
        end
        mode = 2'd1; // switch to DW1-run wiring before start, so
                     // nothing writes on the transition edge
        $display("[TB] Preload of region0 (stem output) complete.");

        dw1_start = 1;
        @(posedge clk);
        dw1_start = 0;
        wait (dw1_done == 1'b1);
        @(posedge clk);
        $display("[TB] DW1 finished at time %0t", $time);

        dup_writes = 0; missing_writes = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (dw1_write_count[i] > 1) dup_writes = dup_writes + 1;
            if (dw1_write_count[i] == 0) missing_writes = missing_writes + 1;
        end
        $display("[DW1] Duplicate writes: %0d, Missing writes: %0d", dup_writes, missing_writes);

        // ---- Readback region1 ----
        mode = 2'd2;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            @(posedge clk);
            readback_addr = i[15:0];
            @(posedge clk);
            @(posedge clk);
            @(posedge clk); // extra settle edge: rd_data0's NBA update on
                             // the previous edge hasn't applied yet when a
                             // blocking read fires in the same active
                             // region -- wait one more edge past it.
            dw1_actual[i] = act_rd_data0;
        end

        // Unconditional dump of the first row (addr 0-20 = pixels
        // (0,0)-(0,20) of channel 0), matched or not -- for
        // eyeballing shift/pattern hypotheses.
        $display("[DW1] ---- addr 0..20 unconditional dump ----");
        for (i = 0; i <= 20; i = i + 1) begin
            $display("[DW1 DUMP] addr=%0d expected=%0d got=%0d %s",
                      i, $signed(dw1_golden[i]), $signed(dw1_actual[i]),
                      (dw1_golden[i] === dw1_actual[i]) ? "" : "<-- MISMATCH");
        end

        errors = 0; first_err_addr = -1;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (dw1_actual[i] !== dw1_golden[i]) begin
                errors = errors + 1;
                if (first_err_addr == -1) first_err_addr = i;
                if (errors <= 30)
                    $display("[DW1 MISMATCH] addr=%0d expected=%0d got=%0d",
                              i, $signed(dw1_golden[i]), $signed(dw1_actual[i]));
            end
        end
        if (errors == 0)
            $display("[DW1] PASS: all %0d outputs match golden.", ACT_DEPTH);
        else
            $display("[DW1] FAIL: %0d/%0d mismatches, first at addr=%0d",
                      errors, ACT_DEPTH, first_err_addr);

        $display("[TB] Done.");
        $finish;
    end

endmodule