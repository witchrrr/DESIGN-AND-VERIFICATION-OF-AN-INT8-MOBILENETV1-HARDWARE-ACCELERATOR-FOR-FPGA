## ============================================================
## Arty A7-100T (XC7A100T-1CSG324C) constraints for fpga_top
## ============================================================

## ---------------- Configuration ----------------
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

## ---------------- 100 MHz clock ----------------
set_property -dict { PACKAGE_PIN E3 IOSTANDARD LVCMOS33 } [get_ports CLK100MHZ]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports CLK100MHZ]

## ============================================================
## 25 MHz accelerator clock - IMPLEMENTATION ONLY
## ============================================================
## mobilenet_top25 -> clock_divider (2-bit counter, count[1] -> BUFG)
## runs the accelerator at 100 MHz / 4 = 25 MHz (net is named clk_50 in the
## RTL but is really 25 MHz). Vivado does not derive a register-driven clock
## by itself, so declare it here.
## Keep this file's "Used in" set to Implementation only (not Synthesis).
## Pin path taken from get_cells output of the synthesized design.
create_generated_clock -name clk_25 -source [get_ports CLK100MHZ] -divide_by 4 \
    [get_pins {u_mobilenet/u_clk_div/count_reg[1]/Q}]



## ---------------- Buttons (active HIGH) ----------------
## BTN0 -> reset (active high, matches RTL), BTN1 -> start
set_property -dict { PACKAGE_PIN D9 IOSTANDARD LVCMOS33 } [get_ports BTN_RST]
set_property -dict { PACKAGE_PIN C9 IOSTANDARD LVCMOS33 } [get_ports BTN_START]

## ---------------- USB-UART (FTDI) ----------------
## Names below are from the FPGA's point of view:
##   UART_RX (FPGA input)  <- PC TX  : pin A9  (board net UART_TXD_IN)
##   UART_TX (FPGA output) -> PC RX  : pin D10 (board net UART_RXD_OUT)
set_property -dict { PACKAGE_PIN A9  IOSTANDARD LVCMOS33 } [get_ports UART_RX]
set_property -dict { PACKAGE_PIN D10 IOSTANDARD LVCMOS33 } [get_ports UART_TX]

## ---------------- LEDs ----------------
## LED[3:0] = predicted class -> green LEDs LD4..LD7
set_property -dict { PACKAGE_PIN H5  IOSTANDARD LVCMOS33 } [get_ports {LED[0]}]
set_property -dict { PACKAGE_PIN J5  IOSTANDARD LVCMOS33 } [get_ports {LED[1]}]
set_property -dict { PACKAGE_PIN T9  IOSTANDARD LVCMOS33 } [get_ports {LED[2]}]
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports {LED[3]}]

## LED_BUSY -> RGB LED0 green channel, LED_DONE -> RGB LED1 green channel
set_property -dict { PACKAGE_PIN F6 IOSTANDARD LVCMOS33 } [get_ports LED_BUSY]
set_property -dict { PACKAGE_PIN J4 IOSTANDARD LVCMOS33 } [get_ports LED_DONE]

## ---------------- Timing exceptions for asynchronous I/O ----------------
## Buttons and UART RX are asynchronous (already 2-FF synchronized in RTL)
set_false_path -from [get_ports {BTN_RST BTN_START UART_RX}]
## LEDs and UART TX are not timing critical
set_false_path -to [get_ports {LED[*] LED_BUSY LED_DONE UART_TX}]
