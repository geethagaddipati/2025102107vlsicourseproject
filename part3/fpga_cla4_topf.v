// ============================================================================
// Part III Q2 - FPGA top for the Boolean board : 4-bit CLA (Fig. 1(i))
// geetha-2025102107        needs : cla.v (module cla4), fpga_common.v
//
// AUTO mode (SW15 = 0): a counter clocked by the test clock gives divided-clock square
// waves that drive the inputs. SW13 SW12 choose which inputs change:
//   00 : ALL change      c0 = clk/2, a0..a3 = clk/4..clk/32, b0..b3 = clk/64..clk/512
//   01 : only c0 changes A = SW3..0 (const), B = SW7..4 (const), c0 = clk/2
//   10 : only A changes  A counts 0..F,  B = SW7..4 (const), c0 = SW8 (const)
//   11 : only B changes  B counts 0..F,  A = SW3..0 (const), c0 = SW8 (const)
// MANUAL mode (SW15 = 1): SW3..0 = A, SW7..4 = B, SW8 = c0
//
//   BTN0 = reset     SW14 = 0 : test clock 1 MHz (scope)   1 : 2 Hz (watch the LEDs)
// OUTPUTS
//   LD3..LD0 = S, LD4 = Cout, LD13..LD12 = pattern (SW13 SW12), LD15 = MANUAL
//   Display 1 : A  B  c0  -        Display 0 : Cout  S
//   PMODA : [0] test clock [1] c0 [2] S0 [3] S1 [4] S2 [5] S3 [6] Cout [7] SYNC
//   PMODB : [0] a0 [1] a1 [2] a2 [3] a3 [4] b0 [5] b1 [6] b2 [7] b3
// ============================================================================
`timescale 1ns / 1ps

module fpga_cla4_top #(parameter integer CLK_HZ = 100_000_000,
                       parameter integer F_FAST = 1_000_000,
                       parameter integer F_SLOW = 2)
(
    input  wire        clk,
    input  wire [3:0]  btn,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [3:0]  D0_AN,
    output wire [7:0]  D0_SEG,
    output wire [3:0]  D1_AN,
    output wire [7:0]  D1_SEG,
    output wire [7:0]  pmoda,
    output wire [7:0]  pmodb
);
    wire rst    = btn[0];
    wire manual = sw[15];
    wire tclk, tick;
    tick_gen #(.CLK_HZ(CLK_HZ), .F_FAST(F_FAST), .F_SLOW(F_SLOW))
        u_tick (.clk(clk), .rst(rst), .slow(sw[14]), .tclk(tclk), .tick(tick));

    // ---------------- divided-clock input generator ----------------
    reg [8:0] cnt;
    always @(posedge clk)
        if (rst) cnt <= 0;
        else if (tick) cnt <= cnt + 1;

    wire [1:0] psel = sw[13:12];
    reg  [3:0] a_auto, b_auto; reg c_auto;
    always @(*) begin
        case (psel)
            2'b00:   begin a_auto = cnt[4:1]; b_auto = cnt[8:5]; c_auto = cnt[0]; end  // all change
            2'b01:   begin a_auto = sw[3:0];  b_auto = sw[7:4];  c_auto = cnt[0]; end  // only c0
            2'b10:   begin a_auto = cnt[3:0]; b_auto = sw[7:4];  c_auto = sw[8];  end  // only A
            default: begin a_auto = sw[3:0];  b_auto = cnt[3:0]; c_auto = sw[8];  end  // only B
        endcase
    end
    wire sync_src = (psel == 2'b00) ? (cnt == 9'd0) : (cnt[3:0] == 4'd0);

    wire [3:0] a_src = manual ? sw[3:0] : a_auto;
    wire [3:0] b_src = manual ? sw[7:4] : b_auto;
    wire       c_src = manual ? sw[8]   : c_auto;

    // ---------------- Fig. 1(i) : input regs -> CLA -> output regs ----------------
    reg  [3:0] a_r, b_r; reg c_r; reg sync_r;          // input registers
    reg  [3:0] s_q;      reg cout_q;                    // output registers
    reg  [3:0] a_q, b_q; reg c_q; reg sync_q;          // copies that line up with S
    wire [3:0] s_w; wire cout_w;
    cla4 u_cla (.a(a_r), .b(b_r), .cin(c_r), .s(s_w), .cout(cout_w));

    always @(posedge clk) begin
        if (rst) begin
            a_r <= 0; b_r <= 0; c_r <= 0; sync_r <= 0;
            s_q <= 0; cout_q <= 0; a_q <= 0; b_q <= 0; c_q <= 0; sync_q <= 0;
        end else if (tick | manual) begin               // MANUAL : registers run every clock
            a_r <= a_src; b_r <= b_src; c_r <= c_src; sync_r <= sync_src;
            s_q <= s_w;   cout_q <= cout_w;
            a_q <= a_r;   b_q <= b_r;   c_q <= c_r;   sync_q <= sync_r;
        end
    end

    assign led   = {manual, 1'b0, psel, 7'd0, cout_q, s_q};
    assign pmoda = {sync_q, cout_q, s_q[3], s_q[2], s_q[1], s_q[0], c_r, tclk};
    assign pmodb = {b_r, a_r};

    sevenseg4 #(.CLK_HZ(CLK_HZ)) u_d1 (.clk(clk), .dig3(a_q), .dig2(b_q), .dig1({3'b0, c_q}),
                                        .dig0(4'h0), .blank(4'b0001),
                                        .an(D1_AN), .seg(D1_SEG));
    sevenseg4 #(.CLK_HZ(CLK_HZ)) u_d0 (.clk(clk), .dig3(4'h0), .dig2(4'h0), .dig1({3'b0, cout_q}),
                                        .dig0(s_q), .blank(4'b1100),
                                        .an(D0_AN), .seg(D0_SEG));
endmodule
