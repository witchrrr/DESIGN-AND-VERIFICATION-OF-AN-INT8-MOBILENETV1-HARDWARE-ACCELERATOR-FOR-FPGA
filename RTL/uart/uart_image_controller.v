`timescale 1ns / 1ps

// Receives exactly 3072 raw image bytes, writes each byte to the
// accelerator's input BRAMs using a request/acknowledge toggle, starts
// inference, then returns the class ID as one binary byte (0..9).
module uart_image_controller (
    input  wire       clk,
    input  wire       reset,

    input  wire [7:0] rx_data,
    input  wire       rx_valid,

    output reg        image_wr_req_toggle,
    output reg [11:0] image_wr_addr,
    output reg signed [7:0] image_wr_data,
    input  wire       image_wr_ack_toggle,

    output reg        accel_start_req,
    input  wire       accel_busy,
    input  wire       accel_done,
    input  wire [3:0] predicted_class,

    output reg  [7:0] tx_data,
    output reg        tx_start,
    input  wire       tx_done
);

    localparam [2:0]
        S_RECEIVE   = 3'd0,
        S_WAIT_WRITE= 3'd1,
        S_WAIT_BUSY = 3'd2,
        S_WAIT_DONE = 3'd3,
        S_WAIT_TX   = 3'd4;

    reg [2:0] state;
    reg [11:0] image_count;

    (* ASYNC_REG = "TRUE" *) reg ack_meta, ack_sync;
    (* ASYNC_REG = "TRUE" *) reg busy_meta, busy_sync;
    (* ASYNC_REG = "TRUE" *) reg done_meta, done_sync;
    (* ASYNC_REG = "TRUE" *) reg [3:0] class_meta, class_sync;

    always @(posedge clk) begin
        if (reset) begin
            ack_meta  <= 1'b0;
            ack_sync  <= 1'b0;
            busy_meta <= 1'b0;
            busy_sync <= 1'b0;
            done_meta <= 1'b0;
            done_sync <= 1'b0;
            class_meta <= 4'd0;
            class_sync <= 4'd0;
        end else begin
            ack_meta  <= image_wr_ack_toggle;
            ack_sync  <= ack_meta;
            busy_meta <= accel_busy;
            busy_sync <= busy_meta;
            done_meta <= accel_done;
            done_sync <= done_meta;
            class_meta <= predicted_class;
            class_sync <= class_meta;
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            state                <= S_RECEIVE;
            image_count          <= 12'd0;
            image_wr_req_toggle  <= 1'b0;
            image_wr_addr        <= 12'd0;
            image_wr_data        <= 8'sd0;
            accel_start_req      <= 1'b0;
            tx_data              <= 8'd0;
            tx_start             <= 1'b0;
        end else begin
            // tx_start is a one-clock-cycle request pulse.
            tx_start <= 1'b0;

            case (state)
                S_RECEIVE: begin
                    accel_start_req <= 1'b0;
                    if (rx_valid) begin
                        image_wr_addr       <= image_count;
                        image_wr_data       <= rx_data;
                        image_wr_req_toggle <= ~image_wr_req_toggle;
                        state               <= S_WAIT_WRITE;
                    end
                end

                S_WAIT_WRITE: begin
                    // Wait until the accelerator clock domain confirms
                    // that this byte has been written to all four replicas.
                    if (ack_sync == image_wr_req_toggle) begin
                        if (image_count == 12'd3071) begin
                            image_count     <= 12'd0;
                            accel_start_req <= 1'b1;
                            state           <= S_WAIT_BUSY;
                        end else begin
                            image_count <= image_count + 1'b1;
                            state <= S_RECEIVE;
                        end
                    end
                end

                S_WAIT_BUSY: begin
                    // Keep start asserted until the accelerator accepts it.
                    if (busy_sync) begin
                        accel_start_req <= 1'b0;
                        state <= S_WAIT_DONE;
                    end
                end

                S_WAIT_DONE: begin
                    if (done_sync) begin
                        tx_data  <= {4'b0000, class_sync};
                        tx_start <= 1'b1;
                        state    <= S_WAIT_TX;
                    end
                end

                S_WAIT_TX: begin
                    if (tx_done)
                        state <= S_RECEIVE;
                end

                default: begin
                    state <= S_RECEIVE;
                    image_count <= 12'd0;
                    accel_start_req <= 1'b0;
                end
            endcase
        end
    end

endmodule
