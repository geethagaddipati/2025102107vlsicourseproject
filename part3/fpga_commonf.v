// ============================================================================
// Part III Q2 - FPGA helpers for the Boolean board (geetha-2025102107)
//   tick_gen        : slow test clock "tclk" + one-cycle enable "tick" at its rising edge
//                     (all adder registers run on the 100 MHz board clock with this enable)
//   debounce_toggle : push-button -> clean on/off toggle
//   sevenseg4       : drives one 4-digit seven-segment display (multiplexed)
// ============================================================================
`timescale 1ns / 1ps

module tick_gen #(parameter integer CLK_HZ = 100_000_000,
                  parameter integer F_FAST = 1_000_000,   // oscilloscope speed
                  parameter integer F_SLOW = 1)           // watch-the-LEDs speed
(
    input  wire clk, rst, slow,
    output reg  tclk,
    output reg  tick
);
    localparam integer HALF_FAST = CLK_HZ / (2*F_FAST);
    localparam integer HALF_SLOW = CLK_HZ / (2*F_SLOW);
    reg  [31:0] cnt;
    wire [31:0] half = slow ? HALF_SLOW : HALF_FAST;
    always @(posedge clk) begin
        tick <= 1'b0;
        if (rst) begin
            cnt <= 0; tclk <= 1'b0;
        end else if (cnt >= half - 1) begin
            cnt  <= 0;
            tclk <= ~tclk;
            tick <= ~tclk;            // tclk going 0 -> 1
        end else
            cnt <= cnt + 1;
    end
endmodule


module debounce_toggle #(parameter integer CLK_HZ = 100_000_000)
(
    input  wire clk, rst, btn,
    output reg  state
);
    localparam integer N = CLK_HZ / 100;      // sample every 10 ms
    reg [31:0] cnt; reg s0, s1;
    always @(posedge clk) begin
        if (rst) begin cnt <= 0; s0 <= 0; s1 <= 0; state <= 1'b0; end
        else if (cnt >= N - 1) begin
            cnt <= 0; s0 <= btn; s1 <= s0;
            if (s0 & ~s1) state <= ~state;     // new press
        end else cnt <= cnt + 1;
    end
endmodule


// one 4-digit display. dig3 is the left-most digit. blank[i] = 1 turns digit i off.
// Boolean board: anodes and segments are active-low (ACTIVE_LOW = 1).
// seg[0..6] = a..g, seg[7] = decimal point.
module sevenseg4 #(parameter integer CLK_HZ = 100_000_000,
                   parameter ACTIVE_LOW = 1)
(
    input  wire       clk,
    input  wire [3:0] dig3, dig2, dig1, dig0,
    input  wire [3:0] blank,
    output wire [3:0] an,
    output wire [7:0] seg
);
    localparam integer N = CLK_HZ / 4000;     // ~1 kHz per digit
    reg [31:0] cnt = 0;
    reg [1:0]  sel = 0;
    always @(posedge clk)
        if (cnt >= N - 1) begin cnt <= 0; sel <= sel + 1; end
        else cnt <= cnt + 1;

    reg [3:0] v;
    always @(*)
        case (sel)
            2'd0: v = dig0;
            2'd1: v = dig1;
            2'd2: v = dig2;
            default: v = dig3;
        endcase

    reg [6:0] g;                               // {g,f,e,d,c,b,a}, 1 = segment on
    always @(*)
        case (v)
            4'h0: g = 7'b0111111;  4'h1: g = 7'b0000110;
            4'h2: g = 7'b1011011;  4'h3: g = 7'b1001111;
            4'h4: g = 7'b1100110;  4'h5: g = 7'b1101101;
            4'h6: g = 7'b1111101;  4'h7: g = 7'b0000111;
            4'h8: g = 7'b1111111;  4'h9: g = 7'b1101111;
            4'hA: g = 7'b1110111;  4'hB: g = 7'b1111100;
            4'hC: g = 7'b0111001;  4'hD: g = 7'b1011110;
            4'hE: g = 7'b1111001;  default: g = 7'b1110001;   // F
        endcase

    wire [3:0] an_on  = (4'b0001 << sel) & ~blank;
    wire [7:0] seg_on = {1'b0, g};
    assign an  = ACTIVE_LOW ? ~an_on  : an_on;
    assign seg = ACTIVE_LOW ? ~seg_on : seg_on;
endmodule