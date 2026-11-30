`timescale 1ns / 1ps
module fpga_uart_top (
    input  wire       CLK100MHZ,
    input  wire       BTN_RST,
    input  wire       BTN_START,
    input  wire       UART_RX,
    output wire       UART_TX,
    output wire [3:0] LED,
    output wire       LED_BUSY,
    output wire       LED_DONE
);

    wire rst;
    (* ASYNC_REG = "TRUE" *) reg [1:0] rst_sync = 2'b11;
    always @(posedge CLK100MHZ)
        rst_sync <= {rst_sync[0], BTN_RST};
    assign rst = rst_sync[1];

    // UART receiver runs from the 100 MHz board clock.
    wire [7:0] rx_data;
    wire rx_valid;

    uart_RX #(
        .CLK_FREQ_HZ(100_000_000),
        .BAUD_RATE(115200)
    ) u_uart_rx (
        .clk(CLK100MHZ),
        .reset(rst),
        .rx(UART_RX),
        .rx_data(rx_data),
        .rx_valid(rx_valid)
    );

    wire [7:0] tx_data;
    wire tx_start;
    wire tx_busy;
    wire tx_done;

    uart_TX #(
        .CLK_FREQ_HZ(100_000_000),
        .BAUD_RATE(115200)
    ) u_uart_tx (
        .clk(CLK100MHZ),
        .reset(rst),
        .tx_data(tx_data),
        .tx_start(tx_start),
        .tx(UART_TX),
        .tx_busy(tx_busy),
        .tx_done(tx_done)
    );

    wire image_wr_req_toggle;
    wire [11:0] image_wr_addr;
    wire signed [7:0] image_wr_data;
    wire image_wr_ack_toggle;
    wire uart_start_req;

    wire accel_busy;
    wire accel_done;
    wire [3:0] predicted_class;

    // Synchronize accelerator status back to the 100 MHz board domain.
    (* ASYNC_REG = "TRUE" *) reg busy_meta = 1'b0, busy_sync = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg done_meta = 1'b0, done_sync = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg [3:0] class_meta = 4'd0, class_sync = 4'd0;

    always @(posedge CLK100MHZ) begin
        if (rst) begin
            busy_meta  <= 1'b0;
            busy_sync  <= 1'b0;
            done_meta  <= 1'b0;
            done_sync  <= 1'b0;
            class_meta <= 4'd0;
            class_sync <= 4'd0;
        end else begin
            busy_meta  <= accel_busy;
            busy_sync  <= busy_meta;
            done_meta  <= accel_done;
            done_sync  <= done_meta;
            class_meta <= predicted_class;
            class_sync <= class_meta;
        end
    end

    // Preserve button-based inference for debugging with the currently
    // loaded/default image. UART uploads start inference automatically.
    (* ASYNC_REG = "TRUE" *) reg [1:0] start_sync = 2'b00;
    reg start_prev = 1'b0;
    reg button_start_req = 1'b0;
    reg done_led = 1'b0;

    always @(posedge CLK100MHZ) begin
        start_sync <= {start_sync[0], BTN_START};
        start_prev <= start_sync[1];

        if (rst)
            button_start_req <= 1'b0;
        else if (start_sync[1] && !start_prev)
            button_start_req <= 1'b1;
        else if (busy_sync)
            button_start_req <= 1'b0;

        if (rst || uart_start_req || button_start_req)
            done_led <= 1'b0;
        else if (done_sync)
            done_led <= 1'b1;
    end

    wire accel_start = uart_start_req | button_start_req;

    uart_image_controller u_image_controller (
        .clk(CLK100MHZ),
        .reset(rst),
        .rx_data(rx_data),
        .rx_valid(rx_valid),

        .image_wr_req_toggle(image_wr_req_toggle),
        .image_wr_addr(image_wr_addr),
        .image_wr_data(image_wr_data),
        .image_wr_ack_toggle(image_wr_ack_toggle),

        .accel_start_req(uart_start_req),
        .accel_busy(accel_busy),
        .accel_done(accel_done),
        .predicted_class(predicted_class),

        .tx_data(tx_data),
        .tx_start(tx_start),
        .tx_done(tx_done)
    );

    mobilenet_top25 u_mobilenet (
        .clk(CLK100MHZ),
        .reset(rst),
        .start(accel_start),

        .image_wr_req_toggle(image_wr_req_toggle),
        .image_wr_addr(image_wr_addr),
        .image_wr_data(image_wr_data),
        .image_wr_ack_toggle(image_wr_ack_toggle),

        .busy(accel_busy),
        .done(accel_done),

        .gap_done(),
        .gap_output_addr(),
        .gap_output_data(),
        .gap_output_valid(),

        .fc_done(),
        .fc_output_addr(),
        .fc_output_data(),
        .fc_output_valid(),

        .predicted_class(predicted_class)
    );
        // ============================================================
    // ILA DEBUG CORE
    // Monitor predicted class, UART reception, image address,
    // and accelerator status.
    // ============================================================


    assign LED      = class_sync;
    assign LED_BUSY = busy_sync;
    assign LED_DONE = done_led;

endmodule