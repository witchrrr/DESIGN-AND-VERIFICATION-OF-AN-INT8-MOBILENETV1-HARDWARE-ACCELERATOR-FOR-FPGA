`timescale 1ns/1ps
module activation_bram_4bank #(
    parameter DATA_W = 8,
    parameter DEPTH  = 65536
)(
    input wire clk,
    input wire wr_en,
    input wire [1:0] wr_bank,
    input wire [$clog2(DEPTH)-3:0] wr_addr,
    input wire signed [DATA_W-1:0] wr_data,

    input wire rd_en0,
    input wire [1:0] rd_bank0,
    input wire [$clog2(DEPTH)-3:0] rd_addr0,
    output reg signed [DATA_W-1:0] rd_data0,

    input wire rd_en1,
    input wire [1:0] rd_bank1,
    input wire [$clog2(DEPTH)-3:0] rd_addr1,
    output reg signed [DATA_W-1:0] rd_data1,

    input wire rd_en2,
    input wire [1:0] rd_bank2,
    input wire [$clog2(DEPTH)-3:0] rd_addr2,
    output reg signed [DATA_W-1:0] rd_data2,

    input wire rd_en3,
    input wire [1:0] rd_bank3,
    input wire [$clog2(DEPTH)-3:0] rd_addr3,
    output reg signed [DATA_W-1:0] rd_data3
);
    localparam integer BANK_DEPTH = DEPTH/4;
    localparam integer BANK_ADDR_W = $clog2(BANK_DEPTH);

    // One physical single-read memory per bank. The four logical
    // read ports are distributed across four banks, rather than
    // making every bank a four-read-port memory.
    wire bank0_wr = wr_en && (wr_bank == 2'd0);
    wire bank1_wr = wr_en && (wr_bank == 2'd1);
    wire bank2_wr = wr_en && (wr_bank == 2'd2);
    wire bank3_wr = wr_en && (wr_bank == 2'd3);

    wire bank0_rd = (rd_en0 && (rd_bank0 == 2'd0)) ||
                    (rd_en1 && (rd_bank1 == 2'd0)) ||
                    (rd_en2 && (rd_bank2 == 2'd0)) ||
                    (rd_en3 && (rd_bank3 == 2'd0));
    wire bank1_rd = (rd_en0 && (rd_bank0 == 2'd1)) ||
                    (rd_en1 && (rd_bank1 == 2'd1)) ||
                    (rd_en2 && (rd_bank2 == 2'd1)) ||
                    (rd_en3 && (rd_bank3 == 2'd1));
    wire bank2_rd = (rd_en0 && (rd_bank0 == 2'd2)) ||
                    (rd_en1 && (rd_bank1 == 2'd2)) ||
                    (rd_en2 && (rd_bank2 == 2'd2)) ||
                    (rd_en3 && (rd_bank3 == 2'd2));
    wire bank3_rd = (rd_en0 && (rd_bank0 == 2'd3)) ||
                    (rd_en1 && (rd_bank1 == 2'd3)) ||
                    (rd_en2 && (rd_bank2 == 2'd3)) ||
                    (rd_en3 && (rd_bank3 == 2'd3));

    // Select the address belonging to whichever lane owns each bank.
    reg [BANK_ADDR_W-1:0] bank0_addr, bank1_addr, bank2_addr, bank3_addr;

    always @(*) begin
        bank0_addr = {BANK_ADDR_W{1'b0}};
        bank1_addr = {BANK_ADDR_W{1'b0}};
        bank2_addr = {BANK_ADDR_W{1'b0}};
        bank3_addr = {BANK_ADDR_W{1'b0}};

        if (rd_en0) begin
            case (rd_bank0)
                2'd0: bank0_addr = rd_addr0;
                2'd1: bank1_addr = rd_addr0;
                2'd2: bank2_addr = rd_addr0;
                2'd3: bank3_addr = rd_addr0;
            endcase
        end
        if (rd_en1) begin
            case (rd_bank1)
                2'd0: bank0_addr = rd_addr1;
                2'd1: bank1_addr = rd_addr1;
                2'd2: bank2_addr = rd_addr1;
                2'd3: bank3_addr = rd_addr1;
            endcase
        end
        if (rd_en2) begin
            case (rd_bank2)
                2'd0: bank0_addr = rd_addr2;
                2'd1: bank1_addr = rd_addr2;
                2'd2: bank2_addr = rd_addr2;
                2'd3: bank3_addr = rd_addr2;
            endcase
        end
        if (rd_en3) begin
            case (rd_bank3)
                2'd0: bank0_addr = rd_addr3;
                2'd1: bank1_addr = rd_addr3;
                2'd2: bank2_addr = rd_addr3;
                2'd3: bank3_addr = rd_addr3;
            endcase
        end
    end

    wire signed [DATA_W-1:0] bank0_data;
    wire signed [DATA_W-1:0] bank1_data;
    wire signed [DATA_W-1:0] bank2_data;
    wire signed [DATA_W-1:0] bank3_data;

    // Four BANK_DEPTHxDATA_W memories instead of four full-DEPTH replicas.
    activation_bram #(.DATA_W(DATA_W), .DEPTH(BANK_DEPTH)) u_bank0 (
        .clk(clk), .wr_en(bank0_wr), .wr_addr(wr_addr), .wr_data(wr_data),
        .rd_en(bank0_rd), .rd_addr(bank0_addr), .rd_data(bank0_data)
    );
    activation_bram #(.DATA_W(DATA_W), .DEPTH(BANK_DEPTH)) u_bank1 (
        .clk(clk), .wr_en(bank1_wr), .wr_addr(wr_addr), .wr_data(wr_data),
        .rd_en(bank1_rd), .rd_addr(bank1_addr), .rd_data(bank1_data)
    );
    activation_bram #(.DATA_W(DATA_W), .DEPTH(BANK_DEPTH)) u_bank2 (
        .clk(clk), .wr_en(bank2_wr), .wr_addr(wr_addr), .wr_data(wr_data),
        .rd_en(bank2_rd), .rd_addr(bank2_addr), .rd_data(bank2_data)
    );
    activation_bram #(.DATA_W(DATA_W), .DEPTH(BANK_DEPTH)) u_bank3 (
        .clk(clk), .wr_en(bank3_wr), .wr_addr(wr_addr), .wr_data(wr_data),
        .rd_en(bank3_rd), .rd_addr(bank3_addr), .rd_data(bank3_data)
    );

    // Remember which bank each lane last validly requested. Gated by
    // rd_enN so this holds indefinitely across idle cycles -- it only
    // moves forward on a genuine new request.
    reg [1:0] lane_bank0_q, lane_bank1_q, lane_bank2_q, lane_bank3_q;

    always @(posedge clk) begin
        if (rd_en0) lane_bank0_q <= rd_bank0;
        if (rd_en1) lane_bank1_q <= rd_bank1;
        if (rd_en2) lane_bank2_q <= rd_bank2;
        if (rd_en3) lane_bank3_q <= rd_bank3;
    end

    // --------------------------------------------------------
    // FIX (revised): purely combinational output mux over the
    // per-bank registered data, selected by lane_bankN_q.
    //
    // bankN_data (from activation_bram) already has natural
    // 1-cycle latency from address to data AND already holds its
    // last value when idle (no else clause on its read port) --
    // so this mux just needs to track which bank each lane last
    // pointed at and combinationally follow it. No second
    // register stage, so total latency stays at 1 cycle (not 2),
    // matching what BOTH PW1's back-to-back 1-cycle pipeline and
    // DW1's REQ->WAIT->MAC pipeline need, while still holding
    // correctly on idle cycles instead of snapping to 0.
    //
    // (An earlier version of this fix gated rd_dataN by a further-
    // delayed lane_enN_q register, adding an extra cycle of
    // latency that happened to accidentally match DW1's 2-cycle
    // REQ->WAIT->MAC expectation but broke PW1's 1-cycle back-to-
    // back pipeline. This version fixes both.)
    // --------------------------------------------------------
    always @(*) begin
        case (lane_bank0_q)
            2'd0: rd_data0 = bank0_data;
            2'd1: rd_data0 = bank1_data;
            2'd2: rd_data0 = bank2_data;
            2'd3: rd_data0 = bank3_data;
        endcase
        case (lane_bank1_q)
            2'd0: rd_data1 = bank0_data;
            2'd1: rd_data1 = bank1_data;
            2'd2: rd_data1 = bank2_data;
            2'd3: rd_data1 = bank3_data;
        endcase
        case (lane_bank2_q)
            2'd0: rd_data2 = bank0_data;
            2'd1: rd_data2 = bank1_data;
            2'd2: rd_data2 = bank2_data;
            2'd3: rd_data2 = bank3_data;
        endcase
        case (lane_bank3_q)
            2'd0: rd_data3 = bank0_data;
            2'd1: rd_data3 = bank1_data;
            2'd2: rd_data3 = bank2_data;
            2'd3: rd_data3 = bank3_data;
        endcase
    end
endmodule