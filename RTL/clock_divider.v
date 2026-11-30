// Free-running divide-by-4 clock (100 MHz -> 25 MHz).
// Identical to the divider used in the verified fixed-image project.
// The counter is NOT reset: clk_50 must keep running while BTN0 (reset)
// is held, otherwise the accelerator (clocked by clk_50) never sees its
// synchronous reset. The reset port is kept only so the instantiation in
// mobilenet_top25 does not need to change.
module clock_divider (
    input  wire clk,
    input  wire reset,   // unused on purpose
    output wire clk_50   // actually 25 MHz
);
    reg [1:0] count = 2'b00;
    always @(posedge clk) count <= count + 1'b1;

    BUFG u_bufg (.I(count[1]), .O(clk_50));
endmodule


//module clock_divider (
//    input  wire clk,
//    input  wire reset,
//    output wire clk_50
//);
//    assign clk_50 = clk;   // simulation test only: no division
//endmodule