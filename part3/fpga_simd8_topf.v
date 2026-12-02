// ============================================================================
// Part III Q2 - FPGA top for the Boolean board : SIMD-reconfigurable 8-bit adder
// geetha-2025102107        needs : cla.v (module cla4), simd8.v, fpga_common.v
//
// AUTO test: a counter clocked by the test clock gives divided-clock square waves
// that drive the inputs. SW13 SW12 choose which inputs change:
//   00 : ALL change       c0 = clk/2, A = clk/4..clk/512, B = clk/1024..clk/131072
//   01 : only c0 changes  A = SW7..0 (const), B = 00,          c0 = clk/2
//                         (set SW7..0 = FF for the worst case A = FF, B = 00)
//   10 : only A changes   A counts 00..FF, B = SW7..0 (const), c0 = SW8 (const)
//   11 : only B changes   B counts 00..FF, A = SW7..0 (const), c0 = SW8 (const)
//
//   BTN0 = reset     SW15 = SIMD_MODE     SW14 = 0 : 1 MHz (scope)   1 : 2 Hz (watch)
//
// MANUAL mode : press BTN1 to toggle MANUAL on / off (LD14 on = MANUAL)
//   SW7..0 = A,  SW15..8 = B,  BTN2 = toggle SIMD_MODE,  BTN3 = toggle c0
//   (in MANUAL the switches are only A and B; BTN0 resets back to AUTO)
// OUTPUTS
//   LD7..LD0 = S, LD8 = cout0 (c4), LD9 = cout (c8), LD15 = SIMD_MODE, LD14 = MANUAL
//   LD13..12 = pattern (AUTO) / LD13 = c0 (MANUAL)
//   Display 1 : A (2 hex)  B (2 hex)        Display 0 : mode  cout  S (2 hex)
//   PMODA : [0] test clock [1] c0 [2] a0 [3] a3 [4] a4 [5] cout0 [6] cout [7] SYNC
//   PMODB : [0..7] = S0 .. S7
// ============================================================================
`timescale 1ns / 1ps

module fpga_simd8_top #(parameter integer CLK_HZ = 100_000_000,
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
    wire rst = btn[0];
    wire manual, mode_man, c0_man;
    debounce_toggle #(.CLK_HZ(CLK_HZ)) u_db1 (.clk(clk), .rst(rst), .btn(btn[1]), .state(manual));
    debounce_toggle #(.CLK_HZ(CLK_HZ)) u_db2 (.clk(clk), .rst(rst), .btn(btn[2]), .state(mode_man));
    debounce_toggle #(.CLK_HZ(CLK_HZ)) u_db3 (.clk(clk), .rst(rst), .btn(btn[3]), .state(c0_man));
    wire mode = manual ? mode_man : sw[15];
    wire tclk, tick;
    tick_gen #(.CLK_HZ(CLK_HZ), .F_FAST(F_FAST), .F_SLOW(F_SLOW))
        u_tick (.clk(clk), .rst(rst), .slow(sw[14]), .tclk(tclk), .tick(tick));

    // ---------------- divided-clock input generator ----------------
    reg [16:0] cnt;
    always @(posedge clk)
        if (rst) cnt <= 0;
        else if (tick) cnt <= cnt + 1;

    wire [1:0] psel = sw[13:12];
    reg  [7:0] a_src, b_src; reg c_src;
    always @(*) begin
        case (psel)
            2'b00:   begin a_src = cnt[8:1]; b_src = cnt[16:9]; c_src = cnt[0]; end  // all change
            2'b01:   begin a_src = sw[7:0];  b_src = 8'h00;     c_src = cnt[0]; end  // only c0
            2'b10:   begin a_src = cnt[7:0]; b_src = sw[7:0];   c_src = sw[8];  end  // only A
            default: begin a_src = sw[7:0];  b_src = cnt[7:0];  c_src = sw[8];  end  // only B
        endcase
    end
    wire sync_src = (psel == 2'b00) ? (cnt == 17'd0) : (cnt[7:0] == 8'd0);

    wire [7:0] a_in = manual ? sw[7:0]  : a_src;
    wire [7:0] b_in = manual ? sw[15:8] : b_src;
    wire       c_in = manual ? c0_man   : c_src;

    // ---------------- registered SIMD adder ----------------
    reg  [7:0] a_r, b_r; reg c_r, m_r, sync_r;
    reg  [7:0] s_q; reg cout0_q, cout_q;
    reg  [7:0] a_q, b_q; reg c_q, m_q, sync_q;
    wire [7:0] s_w; wire cout0_w, cout_w;
    simd8_cla u_dp (.a(a_r), .b(b_r), .cin(c_r), .simd_mode(m_r),
                    .s(s_w), .cout0(cout0_w), .cout(cout_w));

    always @(posedge clk) begin
        if (rst) begin
            a_r <= 0; b_r <= 0; c_r <= 0; m_r <= 0; sync_r <= 0;
            s_q <= 0; cout0_q <= 0; cout_q <= 0; a_q <= 0; b_q <= 0; c_q <= 0; m_q <= 0; sync_q <= 0;
        end else if (tick | manual) begin
            a_r <= a_in;  b_r <= b_in;  c_r <= c_in; m_r <= mode; sync_r <= sync_src;
            s_q <= s_w; cout0_q <= cout0_w; cout_q <= cout_w;
            a_q <= a_r; b_q <= b_r; c_q <= c_r; m_q <= m_r; sync_q <= sync_r;
        end
    end

    assign led   = {m_q, manual, (manual ? {c_q, 1'b0} : psel), 2'd0, cout_q, cout0_q, s_q};
    assign pmoda = {sync_q, cout_q, cout0_q, a_r[4], a_r[3], a_r[0], c_r, tclk};
    assign pmodb = s_q;

    sevenseg4 #(.CLK_HZ(CLK_HZ)) u_d1 (.clk(clk), .dig3(a_q[7:4]), .dig2(a_q[3:0]),
                                        .dig1(b_q[7:4]), .dig0(b_q[3:0]), .blank(4'b0000),
                                        .an(D1_AN), .seg(D1_SEG));
    sevenseg4 #(.CLK_HZ(CLK_HZ)) u_d0 (.clk(clk), .dig3({3'b0, m_q}), .dig2({3'b0, cout_q}),
                                        .dig1(s_q[7:4]), .dig0(s_q[3:0]), .blank(4'b0000),
                                        .an(D0_AN), .seg(D0_SEG));
endmodule
