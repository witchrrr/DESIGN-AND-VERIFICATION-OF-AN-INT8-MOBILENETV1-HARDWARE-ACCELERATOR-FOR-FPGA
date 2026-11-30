`timescale 1ns/1ps
// ============================================================
// TESTBENCH: DW1 + PW1 INDIVIDUAL VERIFICATION (SAME MODULE)
//
// Flow:
//   1. Preload region0 with golden STEM output.
//   2. Run DW1 only and compare region1 against golden DW1 output.
//   3. Do NOT feed the RTL-produced DW1 output into PW1.
//   4. Reinitialize/reload region1 with golden dw1_output.mem.
//   5. Run PW1 only and compare region0 against golden PW1 output.
//
// This is ONE testbench module, but DW1 and PW1 are verified
// independently. This avoids the current DW1->PW1 shared-memory
// integration problem while still keeping both DUTs in one TB.
//
// Edit the file paths below to match your project.
// M_FIXED/SHIFT default to the values already in top.v; if you
// regenerate requant_map.vh, update these to match.
// ============================================================

module tb_dw1_pw1;

    localparam DATA_W = 8;
    localparam ACC_W  = 32;
    localparam IMG_W  = 32;
    localparam CHANNELS = 64;
    localparam PIXELS   = IMG_W*IMG_W;      // 1024
    localparam ACT_DEPTH = CHANNELS*PIXELS; // 65536, must match region depth

    // ---------------- File paths: EDIT THESE ----------------
    localparam STEM_OUTPUT_GOLDEN = "D:/mobilenetv1_fpga/fpga_mem/golden_layers/stem_output.mem";
    localparam DW1_WEIGHTS_FILE   = "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw1_weights.mem";
    localparam DW1_BIAS_FILE      = "D:/mobilenetv1_fpga/fpga_mem/weights_bias/dw1_bias.mem";
    localparam DW1_OUTPUT_GOLDEN  = "D:/mobilenetv1_fpga/fpga_mem/golden_layers/dw1_output.mem";
    localparam PW1_WEIGHTS_FILE   = "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw1_weights.mem";
    localparam PW1_BIAS_FILE      = "D:/mobilenetv1_fpga/fpga_mem/weights_bias/pw1_bias.mem";
    localparam PW1_OUTPUT_GOLDEN  = "D:/mobilenetv1_fpga/fpga_mem/golden_layers/pw1_output.mem";

    // ---------------- Requant params: EDIT IF regenerated ----
    localparam signed [31:0] DW1_M_FIXED = 32'sd1434601013;
    localparam integer       DW1_SHIFT   = 36;
    localparam signed [31:0] PW1_M_FIXED = 32'sd1943954956;
    localparam integer       PW1_SHIFT   = 38;

    reg clk = 0;
    reg reset = 1;
    always #5 clk = ~clk;

    // ============================================================
    // Activation memory: region0 / region1, 4-bank each, matching
    // top.v's ping-pong + bank addressing exactly.
    // ============================================================
    reg               act_wr_en;
    reg  [15:0]       act_wr_addr;
    reg  signed [DATA_W-1:0] act_wr_data;
    reg               act_wr_region;   // 0 = write region0, 1 = write region1

    reg  [3:0]        act_rd_en;
    reg  [15:0]       act_rd_addr0, act_rd_addr1, act_rd_addr2, act_rd_addr3;
    reg               act_rd_region;   // 0 = read region0, 1 = read region1
    wire signed [DATA_W-1:0] act_rd_data0, act_rd_data1, act_rd_data2, act_rd_data3;

    reg [5:0] act_w; // current feature-map width for bank hashing (32 for DW1/PW1)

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

    // ============================================================
    // DW1 weight/bias ROMs (standalone, own address space at 0)
    // ============================================================
    wire [11:0] dw1_w_addr0, dw1_w_addr1, dw1_w_addr2, dw1_w_addr3;
    wire dw1_w_en0, dw1_w_en1, dw1_w_en2, dw1_w_en3;
    wire signed [DATA_W-1:0] dw1_w_data0, dw1_w_data1, dw1_w_data2, dw1_w_data3;

    // dw1_weights.mem is a FLAT file: one byte per line, 64*12=768
    // entries (9 real weights + 3 pad bytes per channel), NOT
    // pre-split into 4 bank files. De-interleave it here the same
    // way weight_rom.v's bank convention works: flat index j lives
    // in bank j%4, word j/4 -- which is exactly what dw1_w_addr0
    // (already a word index) selects.
    localparam DW1_WFLAT_DEPTH = 64*12; // 768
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
    // NOTE: if your export flow ALSO produces pre-split per-bank
    // files (dw1_weights_b0.mem..b3.mem), those are equivalent to
    // this de-interleave and you can swap back to weight_rom if you
    // prefer -- this path just works directly off the flat file
    // that actually exists per your XSim warning.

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

    // ============================================================
    // PW1 weight/bias ROM + engine
    // ============================================================
    wire [15:0] pw1_w_addr0,pw1_w_addr1,pw1_w_addr2,pw1_w_addr3;
    wire pw1_w_en;
    wire signed [DATA_W-1:0] pw1_w_data0,pw1_w_data1,pw1_w_data2,pw1_w_data3;
    wire [16:0] pw1_w_word_addr = pw1_w_addr0[15:2]; // matches top.v's {1'd0,pw1_w_addr0[15:2]} shift

    // Same situation as DW1: pw1_weights.mem is a flat file,
    // 64*64=4096 entries, one byte per line. De-interleave the
    // same way (flat index j -> bank j%4, word j/4).
    localparam PW1_WFLAT_DEPTH = 64*64; // 4096
    reg [7:0] pw1_wflat [0:PW1_WFLAT_DEPTH-1];
    reg signed [DATA_W-1:0] pw1_w_data0_r, pw1_w_data1_r, pw1_w_data2_r, pw1_w_data3_r;
    initial $readmemh(PW1_WEIGHTS_FILE, pw1_wflat);
    always @(posedge clk) begin
        if (pw1_w_en) begin
            pw1_w_data0_r <= pw1_wflat[pw1_w_word_addr*4 + 0];
            pw1_w_data1_r <= pw1_wflat[pw1_w_word_addr*4 + 1];
            pw1_w_data2_r <= pw1_wflat[pw1_w_word_addr*4 + 2];
            pw1_w_data3_r <= pw1_wflat[pw1_w_word_addr*4 + 3];
        end
    end
    assign pw1_w_data0 = pw1_w_data0_r;
    assign pw1_w_data1 = pw1_w_data1_r;
    assign pw1_w_data2 = pw1_w_data2_r;
    assign pw1_w_data3 = pw1_w_data3_r;

    wire [7:0] pw1_b_addr; wire pw1_b_en; wire signed [ACC_W-1:0] pw1_b_data;
    bias_rom #(.ACC_W(ACC_W), .ADDR_W(8), .DEPTH(64), .MEM_FILE(PW1_BIAS_FILE)) u_pw1_brom (
        .clk(clk), .rd_en(pw1_b_en), .rd_addr(pw1_b_addr), .rd_data(pw1_b_data)
    );

    wire [15:0] pw1_in_addr0,pw1_in_addr1,pw1_in_addr2,pw1_in_addr3;
    wire pw1_in_en;
    wire [15:0] pw1_out_addr; wire pw1_out_en; wire signed [DATA_W-1:0] pw1_out_data;
    wire pw1_busy, pw1_done;
    reg pw1_start;

    pw1_top_4mac #(.DATA_W(DATA_W),.ACC_W(ACC_W),.IMG_W(IMG_W),.OUT_W(IMG_W),
        .IN_CHANNELS(CHANNELS),.OUT_CHANNELS(CHANNELS),
        .M_FIXED(PW1_M_FIXED),.SHIFT(PW1_SHIFT),.DEBUG_ONE_PIXEL(0)
    ) u_pw1 (
        .clk(clk),.reset(reset),.start(pw1_start),
        .input_addr0(pw1_in_addr0),.input_addr1(pw1_in_addr1),.input_addr2(pw1_in_addr2),.input_addr3(pw1_in_addr3),
        .input_rd_en(pw1_in_en),
        .input_rd_data0(act_rd_data0),.input_rd_data1(act_rd_data1),.input_rd_data2(act_rd_data2),.input_rd_data3(act_rd_data3),
        .weight_addr0(pw1_w_addr0),.weight_addr1(pw1_w_addr1),.weight_addr2(pw1_w_addr2),.weight_addr3(pw1_w_addr3),
        .weight_rd_en(pw1_w_en),
        .weight_rd_data0(pw1_w_data0),.weight_rd_data1(pw1_w_data1),.weight_rd_data2(pw1_w_data2),.weight_rd_data3(pw1_w_data3),
        .bias_addr(pw1_b_addr),.bias_rd_en(pw1_b_en),.bias_rd_data(pw1_b_data),
        .output_addr(pw1_out_addr),.output_wr_en(pw1_out_en),.output_wr_data(pw1_out_data),
        .busy(pw1_busy),.done(pw1_done)
    );

    // ============================================================
    // Activation mux: only two "layers" active in this TB
    //   state 0 = idle/preload, 1 = DW1 running, 2 = PW1 running
    // ============================================================
    reg [1:0] run_state; // 0=idle, 1=dw1, 2=pw1

    always @(*) begin
        act_w = 6'd32; // both DW1 and PW1 operate on the 32x32 map
        case (run_state)
            1: begin // DW1: read region0, write region1
                act_rd_region = 1'b0;
                act_wr_region = 1'b1;
                act_rd_en   = {dw1_in_en3,dw1_in_en2,dw1_in_en1,dw1_in_en0};
                act_rd_addr0 = dw1_in_addr0; act_rd_addr1 = dw1_in_addr1;
                act_rd_addr2 = dw1_in_addr2; act_rd_addr3 = dw1_in_addr3;
                act_wr_en   = dw1_out_en;
                act_wr_addr = dw1_out_addr;
                act_wr_data = dw1_out_data;
            end
            2: begin // PW1: read region1, write region0
                act_rd_region = 1'b1;
                act_wr_region = 1'b0;
                act_rd_en   = {4{pw1_in_en}};
                act_rd_addr0 = pw1_in_addr0; act_rd_addr1 = pw1_in_addr1;
                act_rd_addr2 = pw1_in_addr2; act_rd_addr3 = pw1_in_addr3;
                act_wr_en   = pw1_out_en;
                act_wr_addr = pw1_out_addr;
                act_wr_data = pw1_out_data;
            end
            default: begin
                act_rd_region = 1'b0; act_wr_region = 1'b0;
                act_rd_en = 4'b0; act_rd_addr0=0; act_rd_addr1=0; act_rd_addr2=0; act_rd_addr3=0;
                act_wr_en = 1'b0; act_wr_addr = 0; act_wr_data = 0;
            end
        endcase
    end

    // ============================================================
    // Preload / readback storage
    // ============================================================
    reg signed [7:0] stem_out_mem [0:ACT_DEPTH-1];
    reg signed [7:0] dw1_golden   [0:ACT_DEPTH-1];
    reg signed [7:0] pw1_golden   [0:ACT_DEPTH-1];
    reg signed [7:0] dw1_actual   [0:ACT_DEPTH-1];
    reg signed [7:0] pw1_actual   [0:ACT_DEPTH-1];
    integer dw1_write_count [0:ACT_DEPTH-1];
    integer pw1_write_count [0:ACT_DEPTH-1];

    integer i;
    integer errors;
    integer first_err_addr;
    integer dup_writes, missing_writes;
    reg loaded_ok;

    // Track write-address hits per layer to catch duplicate/missing
    // writes the same way the stem testbench does.
    always @(posedge clk) begin
        if (run_state == 1 && dw1_out_en)
            dw1_write_count[dw1_out_addr] <= dw1_write_count[dw1_out_addr] + 1;
        if (run_state == 2 && pw1_out_en)
            pw1_write_count[pw1_out_addr] <= pw1_write_count[pw1_out_addr] + 1;
    end

    // ============================================================
    // Preload tasks
    // ============================================================

    // DW1 input: golden STEM -> region0
    task preload_stem_to_region0;
        integer a;
        begin
            @(posedge clk);
            for (a = 0; a < ACT_DEPTH; a = a + 1) begin
                run_state       = 0;
                act_w           = 6'd32;
                act_wr_en       = 1'b1;
                act_wr_region   = 1'b0;
                act_wr_addr     = a[15:0];
                act_wr_data     = stem_out_mem[a];
                @(posedge clk);
            end
            act_wr_en = 1'b0;
            @(posedge clk);
        end
    endtask

    // PW1 input: golden DW1 -> region1.
    // This deliberately does NOT use the RTL-produced DW1 region.
    task preload_dw1_golden_to_region1;
        integer a;
        begin
            @(posedge clk);
            for (a = 0; a < ACT_DEPTH; a = a + 1) begin
                run_state       = 0;
                act_w           = 6'd32;
                act_wr_en       = 1'b1;
                act_wr_region   = 1'b1;
                act_wr_addr     = a[15:0];
                act_wr_data     = dw1_golden[a];
                @(posedge clk);
            end
            act_wr_en = 1'b0;
            @(posedge clk);
        end
    endtask

    initial begin
        reset = 1;
        dw1_start = 0;
        pw1_start = 0;
        run_state = 0;

        act_wr_en = 0;
        act_wr_addr = 0;
        act_wr_data = 0;
        act_wr_region = 0;

        act_rd_en = 0;
        act_rd_addr0 = 0;
        act_rd_addr1 = 0;
        act_rd_addr2 = 0;
        act_rd_addr3 = 0;
        act_rd_region = 0;

        errors = 0;
        first_err_addr = -1;

        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            dw1_write_count[i] = 0;
            pw1_write_count[i] = 0;
        end

        // ---- Load reference data ----
        $readmemh(STEM_OUTPUT_GOLDEN, stem_out_mem);
        $readmemh(DW1_OUTPUT_GOLDEN,  dw1_golden);
        $readmemh(PW1_OUTPUT_GOLDEN,  pw1_golden);

        repeat (4) @(posedge clk);
        reset = 0;
        repeat (4) @(posedge clk);

        // ========================================================
        // PHASE 1: DW1 STANDALONE
        // STEM GOLDEN -> DW1 RTL -> DW1 GOLDEN
        // ========================================================

        preload_stem_to_region0;
        $display("[TB] DW1 input preload: golden STEM -> region0 complete.");

        // Clear DW1 write counters before the real DW1 run.
        for (i = 0; i < ACT_DEPTH; i = i + 1)
            dw1_write_count[i] = 0;

        run_state = 1;
        @(posedge clk);
        dw1_start = 1;
        @(posedge clk);
        dw1_start = 0;

        wait (dw1_done == 1'b1);
        @(posedge clk);

        $display("[TB] DW1 finished at time %0t", $time);

        dup_writes = 0;
        missing_writes = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (dw1_write_count[i] > 1) dup_writes = dup_writes + 1;
            if (dw1_write_count[i] == 0) missing_writes = missing_writes + 1;
        end

        $display("[DW1] Duplicate writes: %0d, Missing writes: %0d",
                 dup_writes, missing_writes);

        // ---- Read back RTL DW1 output from region1 ----
        run_state = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            @(posedge clk);
            act_w = 6'd32;
            act_rd_region = 1'b1;
            act_rd_en = 4'b0001;
            act_rd_addr0 = i[15:0];

            @(posedge clk);
            @(posedge clk);
            @(posedge clk);

            dw1_actual[i] = act_rd_data0;
        end
        act_rd_en = 4'b0000;

        errors = 0;
        first_err_addr = -1;

        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (dw1_actual[i] !== dw1_golden[i]) begin
                errors = errors + 1;
                if (first_err_addr == -1)
                    first_err_addr = i;

                if (errors <= 20)
                    $display("[DW1 MISMATCH] addr=%0d expected=%0d got=%0d",
                             i, $signed(dw1_golden[i]), $signed(dw1_actual[i]));
            end
        end

        if (errors == 0)
            $display("[DW1] PASS: all %0d outputs match golden.", ACT_DEPTH);
        else
            $display("[DW1] FAIL: %0d/%0d mismatches, first at addr=%0d",
                     errors, ACT_DEPTH, first_err_addr);

        // ========================================================
        // PHASE 2: PW1 STANDALONE
        // GOLDEN DW1 -> PW1 RTL -> PW1 GOLDEN
        //
        // IMPORTANT:
        // Reload region1 from dw1_output.mem. PW1 therefore does
        // not depend on the RTL DW1 result above.
        // ========================================================

        preload_dw1_golden_to_region1;
        $display("[TB] PW1 input preload: golden DW1 -> region1 complete.");

        for (i = 0; i < ACT_DEPTH; i = i + 1)
            pw1_write_count[i] = 0;

        run_state = 2;
        @(posedge clk);
        pw1_start = 1;
        @(posedge clk);
        pw1_start = 0;

        wait (pw1_done == 1'b1);
        @(posedge clk);

        $display("[TB] PW1 finished at time %0t", $time);

        dup_writes = 0;
        missing_writes = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (pw1_write_count[i] > 1) dup_writes = dup_writes + 1;
            if (pw1_write_count[i] == 0) missing_writes = missing_writes + 1;
        end

        $display("[PW1] Duplicate writes: %0d, Missing writes: %0d",
                 dup_writes, missing_writes);

        // ---- Read back RTL PW1 output from region0 ----
        run_state = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            @(posedge clk);
            act_w = 6'd32;
            act_rd_region = 1'b0;
            act_rd_en = 4'b0001;
            act_rd_addr0 = i[15:0];

            @(posedge clk);
            @(posedge clk);
            @(posedge clk);

            pw1_actual[i] = act_rd_data0;
        end
        act_rd_en = 4'b0000;

        errors = 0;
        first_err_addr = -1;

        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (pw1_actual[i] !== pw1_golden[i]) begin
                errors = errors + 1;
                if (first_err_addr == -1)
                    first_err_addr = i;

                if (errors <= 20)
                    $display("[PW1 MISMATCH] addr=%0d expected=%0d got=%0d",
                             i, $signed(pw1_golden[i]), $signed(pw1_actual[i]));
            end
        end

        if (errors == 0)
            $display("[PW1] PASS: all %0d outputs match golden.", ACT_DEPTH);
        else
            $display("[PW1] FAIL: %0d/%0d mismatches, first at addr=%0d",
                     errors, ACT_DEPTH, first_err_addr);

        // ========================================================
        // FINAL SUMMARY
        // ========================================================

        $display("");
        $display("============================================================");
        $display("           DW1 + PW1 INDIVIDUAL VERIFICATION");
        $display("============================================================");

        // Re-evaluate both result arrays so the summary is explicit.
        errors = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1)
            if (dw1_actual[i] !== dw1_golden[i])
                errors = errors + 1;

        if (errors == 0)
            $display("[SUMMARY] DW1 standalone: PASS");
        else
            $display("[SUMMARY] DW1 standalone: FAIL (%0d mismatches)", errors);

        errors = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1)
            if (pw1_actual[i] !== pw1_golden[i])
                errors = errors + 1;

        if (errors == 0)
            $display("[SUMMARY] PW1 standalone: PASS");
        else
            $display("[SUMMARY] PW1 standalone: FAIL (%0d mismatches)", errors);

        // Final explicit pass/fail check.
        errors = 0;
        for (i = 0; i < ACT_DEPTH; i = i + 1) begin
            if (dw1_actual[i] !== dw1_golden[i])
                errors = errors + 1;
            if (pw1_actual[i] !== pw1_golden[i])
                errors = errors + 1;
        end

        if (errors == 0)
            $display("[SUMMARY] BOTH INDIVIDUAL TESTS PASS.");
        else
            $display("[SUMMARY] VERIFICATION FAILED: %0d total mismatches.", errors);

        $display("============================================================");
        $display("[TB] Done.");
        $finish;
    end

endmodule