`timescale 1ns/1ps
// ============================================================
// MobileNetV1 Top-Level Testbench -- per-layer verification
//
// mobilenet_top has no external port to read back intermediate
// activations, so this testbench passively MIRRORS every write
// the DUT makes (via hierarchical reference to
// uut.act_wr_en/addr/data/region) into two shadow arrays,
// recording exactly where data actually went -- with zero
// assumptions about whether the region ping-pong logic itself
// is correct. After each layer's `done` fires, it also snoops
// uut.act_wr_region at that exact cycle (before `state`
// advances) to know which shadow region that layer just wrote
// to, then compares it against that layer's golden .mem file.
//
// If the region assignment between blocks has an off-by-one
// (suspected but not yet confirmed -- see conversation), this
// will show up as a layer failing right after a previously
// passing layer, with the PREVIOUS layer's correct data still
// sitting untouched in the other shadow region -- a distinctive,
// diagnosable signature rather than generic garbage.
// ============================================================

module tb_mobilenet_top;

    parameter DATA_W     = 8;
    parameter ACC_W      = 32;
    parameter CLK_PERIOD = 10; // 100 MHz -- change to 20 if your
                                // real design is constrained to 50 MHz

    parameter INPUT_MEM_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/input/input_image.mem";
    parameter FC_BIAS_FILE =
        "D:/mobilenetv1_fpga/fpga_mem/weights_bias/fc_bias.mem";

    // ---------------- Golden layer outputs ----------------
    localparam GOLDEN_DIR = "D:/mobilenetv1_fpga/fpga_mem/golden_layers/";

    // ============================================================
    // CLOCK / CONTROL
    // ============================================================
    reg clk, reset, start;
    wire busy, done;

    wire gap_done;
    wire [7:0] gap_output_addr;
    wire signed [ACC_W-1:0] gap_output_data;
    wire gap_output_valid;

    wire fc_done;
    wire [3:0] fc_output_addr;
    wire signed [ACC_W-1:0] fc_output_data;
    wire fc_output_valid;

    wire [3:0] predicted_class;

    mobilenet_top #(
        .DATA_W(DATA_W), .ACC_W(ACC_W),
        .INPUT_MEM_FILE(INPUT_MEM_FILE),
        .FC_BIAS_FILE(FC_BIAS_FILE)
    ) uut (
        .clk(clk), .reset(reset), .start(start),
        .busy(busy), .done(done),
        .gap_done(gap_done),
        .gap_output_addr(gap_output_addr),
        .gap_output_data(gap_output_data),
        .gap_output_valid(gap_output_valid),
        .fc_done(fc_done),
        .fc_output_addr(fc_output_addr),
        .fc_output_data(fc_output_data),
        .fc_output_valid(fc_output_valid),
        .predicted_class(predicted_class)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ============================================================
    // STATE NAME / TRANSITION MONITOR (kept from the original TB --
    // useful for seeing which layer is running and for how long)
    // ============================================================
    integer total_cycles;
    reg [4:0] prev_state;
    integer layer_start_cycle;

    function automatic [127:0] get_state_name(input [4:0] st);
        begin
            case (st)
                5'd0:  get_state_name = "T_IDLE";
                5'd1:  get_state_name = "T_STEM";
                5'd2:  get_state_name = "T_DW1";
                5'd3:  get_state_name = "T_PW1";
                5'd4:  get_state_name = "T_DW2";
                5'd5:  get_state_name = "T_PW2";
                5'd6:  get_state_name = "T_DW3";
                5'd7:  get_state_name = "T_PW3";
                5'd8:  get_state_name = "T_DW4";
                5'd9:  get_state_name = "T_PW4";
                5'd10: get_state_name = "T_DW5";
                5'd11: get_state_name = "T_PW5";
                5'd12: get_state_name = "T_DW6";
                5'd13: get_state_name = "T_PW6";
                5'd14: get_state_name = "T_DW7";
                5'd15: get_state_name = "T_PW7";
                5'd16: get_state_name = "T_GAP";
                5'd17: get_state_name = "T_FC";
                5'd18: get_state_name = "T_DONE";
                default: get_state_name = "UNKNOWN";
            endcase
        end
    endfunction

    always @(posedge clk) begin
        if (reset) total_cycles <= 0;
        else total_cycles <= total_cycles + 1;
    end

    always @(posedge clk) begin
        if (reset) begin
            prev_state <= 5'd0;
            layer_start_cycle <= 0;
        end else if (uut.state != prev_state) begin
            $display("[%0t ns | Cycle %0d] STATE: %s -> %s | Duration: %0d cycles",
                $time, total_cycles, get_state_name(prev_state),
                get_state_name(uut.state), total_cycles - layer_start_cycle);
            prev_state <= uut.state;
            layer_start_cycle <= total_cycles;
        end
    end

    // ============================================================
    // PASSIVE WRITE MIRROR -- records exactly what the DUT wrote
    // and where, with no assumption about region-logic correctness
    // ============================================================
    reg signed [7:0] region0_shadow [0:65535];
    reg signed [7:0] region1_shadow [0:65535];

    always @(posedge clk) begin
        if (uut.act_wr_en) begin
            if (uut.act_wr_region)
                region1_shadow[uut.act_wr_addr] <= uut.act_wr_data;
            else
                region0_shadow[uut.act_wr_addr] <= uut.act_wr_data;
        end
    end

    // ============================================================
    // PER-LAYER GOLDEN COMPARISON
    // ============================================================
    reg signed [7:0] golden_tmp [0:65535]; // reused scratch buffer

    integer total_layer_fails;

    task check_layer;
        input [8*8-1:0]  name;       // short layer name, e.g. "STEM"
        input            region_sel; // which shadow region to check
        input integer    size;
        input [8*160-1:0] golden_path;
        integer k, errs, first_err;
        reg signed [7:0] actual_v, golden_v;
        begin
            $readmemh(golden_path, golden_tmp);
            errs = 0; first_err = -1;
            for (k = 0; k < size; k = k + 1) begin
                golden_v = golden_tmp[k];
                actual_v = region_sel ? region1_shadow[k] : region0_shadow[k];
                if (actual_v !== golden_v) begin
                    errs = errs + 1;
                    if (first_err == -1) first_err = k;
                end
            end
            if (errs == 0) begin
                $display("[%0s] PASS: all %0d values match golden. (region%0d)",
                          name, size, region_sel);
            end else begin
                total_layer_fails = total_layer_fails + 1;
                $display("[%0s] FAIL: %0d/%0d mismatches, first at addr=%0d (region%0d)",
                          name, errs, size, first_err, region_sel);
                $display("        expected=%0d got=%0d",
                          $signed(golden_tmp[first_err]),
                          $signed(region_sel ? region1_shadow[first_err] : region0_shadow[first_err]));
            end
        end
    endtask

    // ============================================================
    // MAIN SEQUENCE
    // ============================================================
    integer c;
    reg signed [ACC_W-1:0] class_logits [0:9];
    reg signed [31:0] fc_golden [0:9];
    integer fc_errs, fc_first_err;
    reg [15:0] tmpword;
    reg region_capture; // snoops act_wr_region at the instant `done`
                         // fires, BEFORE the FSM advances to the next
                         // layer and act_wr_region starts reflecting
                         // that next layer's region instead

    initial begin
        clk = 0;
        reset = 1'b1;
        start = 1'b0;
        total_layer_fails = 0;
        for (c = 0; c < 10; c = c + 1) class_logits[c] = 0;

        $display("");
        $display("============================================================");
        $display("     MOBILENETV1 TOP-LEVEL TESTBENCH -- PER-LAYER CHECK");
        $display("============================================================");
        $display(" Input file : %s", INPUT_MEM_FILE);
        $display(" Clock      : %0d MHz", 1000/CLK_PERIOD);
        $display("============================================================");
        $display("");

        #(CLK_PERIOD*10);
        @(posedge clk);
        reset = 1'b0;
        $display("[%0t ns] Reset deactivated.", $time);

        #(CLK_PERIOD*5);
        @(posedge clk);
        start = 1'b1;
        $display("[%0t ns] Start signal asserted.", $time);
        @(posedge clk);
        start = 1'b0;

        // ---------------- STEM ----------------
        wait (uut.stem_done == 1'b1);
        region_capture = uut.act_wr_region; // capture BEFORE state advances
        repeat (4) @(posedge clk);
        check_layer("STEM",    region_capture, 65536, {GOLDEN_DIR, "stem_output.mem"});

        // ---------------- DW1 / PW1 ----------------
        wait (uut.dw1_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW1",     region_capture, 65536, {GOLDEN_DIR, "dw1_output.mem"});

        wait (uut.pw1_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW1",     region_capture, 65536, {GOLDEN_DIR, "pw1_output.mem"});

        // ---------------- DW2 / PW2 ----------------
        wait (uut.dw2_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW2",     region_capture, 16384, {GOLDEN_DIR, "dw2_output.mem"});

        wait (uut.pw2_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW2",     region_capture, 32768, {GOLDEN_DIR, "pw2_output.mem"});

        // ---------------- DW3 / PW3 ----------------
        wait (uut.dw3_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW3",     region_capture, 32768, {GOLDEN_DIR, "dw3_output.mem"});

        wait (uut.pw3_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW3",     region_capture, 32768, {GOLDEN_DIR, "pw3_output.mem"});

        // ---------------- DW4 / PW4 ----------------
        wait (uut.dw4_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW4",     region_capture, 8192,  {GOLDEN_DIR, "dw4_output.mem"});

        wait (uut.pw4_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW4",     region_capture, 16384, {GOLDEN_DIR, "pw4_output.mem"});

        // ---------------- DW5 / PW5 ----------------
        wait (uut.dw5_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW5",     region_capture, 16384, {GOLDEN_DIR, "dw5_output.mem"});

        wait (uut.pw5_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW5",     region_capture, 16384, {GOLDEN_DIR, "pw5_output.mem"});

        // ---------------- DW6 / PW6 ----------------
        wait (uut.dw6_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW6",     region_capture, 16384, {GOLDEN_DIR, "dw6_output.mem"});

        wait (uut.pw6_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW6",     region_capture, 16384, {GOLDEN_DIR, "pw6_output.mem"});

        // ---------------- DW7 / PW7 ----------------
        wait (uut.dw7_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("DW7",     region_capture, 16384, {GOLDEN_DIR, "dw7_output.mem"});

        wait (uut.pw7_done == 1'b1);
        region_capture = uut.act_wr_region;
        repeat (4) @(posedge clk);
        check_layer("PW7",     region_capture, 16384, {GOLDEN_DIR, "pw7_output.mem"});

        // ---------------- Wait for full inference ----------------
        wait (done == 1'b1);

        $display("");
        $display("============================================================");
        $display("                 INFERENCE COMPLETE");
        $display("============================================================");
        $display(" Total Execution Time : %0t ns", $time);
        $display(" Total Clock Cycles   : %0d", total_cycles);
        $display("============================================================");
        $display("");

        // ---------------- FC logits vs golden ----------------
        $readmemh({GOLDEN_DIR, "fc_output.mem"}, fc_golden);
        // fc_output.mem stores 32-bit two's-complement words; the
        // per-value $readmemh above already yields signed 32-bit
        // ints in fc_golden since it's declared signed.

        fc_errs = 0; fc_first_err = -1;
        $display("-------------------------------------------");
        $display("   CLASS LOGIT SUMMARY (RTL vs golden)");
        $display("-------------------------------------------");
        $display(" Class | RTL Logit   | Golden Logit");
        $display("-------+-------------+-------------");
        for (c = 0; c < 10; c = c + 1) begin
            $display("   %0d   | %10d  | %10d %s",
                      c, $signed(class_logits[c]), $signed(fc_golden[c]),
                      (c == predicted_class) ? "<-- PREDICTED" : "");
            if (class_logits[c] !== fc_golden[c]) begin
                fc_errs = fc_errs + 1;
                if (fc_first_err == -1) fc_first_err = c;
            end
        end
        $display("-------------------------------------------");
        if (fc_errs == 0)
            $display("[FC] PASS: all 10 logits match golden.");
        else begin
            total_layer_fails = total_layer_fails + 1;
            $display("[FC] FAIL: %0d/10 logits mismatch, first at class=%0d",
                      fc_errs, fc_first_err);
        end
        $display(" PREDICTED CLASS: %0d", predicted_class);
        $display("-------------------------------------------");
        $display("");

        // ---------------- Overall summary ----------------
        $display("============================================================");
        if (total_layer_fails == 0)
            $display("[OVERALL] PASS: every layer matches golden end to end.");
        else
            $display("[OVERALL] FAIL: %0d layer(s)/stage(s) mismatched.", total_layer_fails);
        $display("============================================================");

        #(CLK_PERIOD*10);
        $finish;
    end

    // ============================================================
    // FC LOGIT CAPTURE (unchanged from original TB)
    // ============================================================
    always @(posedge clk) begin
        if (fc_output_valid) begin
            class_logits[fc_output_addr] <= fc_output_data;
        end
    end

    // ============================================================
    // 200 ms SAFETY TIMEOUT
    // ============================================================
    initial begin
        #200000000;
        $display("");
        $display("============================================================");
        $display("[ERROR] SIMULATION TIMEOUT");
        $display("============================================================");
        $display("");
        $finish;
    end

endmodule