// ============================================================================
// Part III Q1 - 4-bit Carry Look-Ahead Adder (behavioural)
// geetha-2025102107
//
//   cla4      : combinational 4-bit CLA  (P/G generator -> CLA generator -> sum)
//   cla4_top  : complete circuit of Fig. 1(i) : input registers -> cla4 -> output registers
//               (positive-edge D flip-flops, same structure as the transistor-level design)
// ============================================================================
`timescale 1ns / 1ps

module cla4 (
    input  wire [3:0] a,
    input  wire [3:0] b,
    input  wire       cin,
    output reg  [3:0] s,
    output reg        cout
);
    reg [3:0] p, g;      // propagate / generate
    reg [4:0] c;         // carries c0..c4

    always @(*) begin
        // ---- P/G generator ----
        p = a ^ b;
        g = a & b;
        // ---- carry look-ahead generator (all carries in parallel from c0) ----
        c[0] = cin;
        c[1] = g[0] | (p[0] & c[0]);
        c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & c[0]);
        c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) | (p[2] & p[1] & p[0] & c[0]);
        c[4] = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1]) | (p[3] & p[2] & p[1] & g[0])
                    | (p[3] & p[2] & p[1] & p[0] & c[0]);
        // ---- sum ----
        s    = p ^ c[3:0];
        cout = c[4];
    end
endmodule


module cla4_top (
    input  wire       clk,
    input  wire       rst,        // synchronous, active-high (clears all registers)
    input  wire [3:0] a_in,
    input  wire [3:0] b_in,
    input  wire       cin_in,
    output reg  [3:0] s_out,
    output reg        cout_out
);
    // input registers (9 DFFs)
    reg  [3:0] a_r, b_r;
    reg        cin_r;
    // adder outputs
    wire [3:0] s_w;
    wire       cout_w;

    always @(posedge clk) begin
        if (rst) begin
            a_r <= 4'd0;  b_r <= 4'd0;  cin_r <= 1'b0;
        end else begin
            a_r <= a_in;  b_r <= b_in;  cin_r <= cin_in;
        end
    end

    cla4 u_cla (.a(a_r), .b(b_r), .cin(cin_r), .s(s_w), .cout(cout_w));

    // output registers (5 DFFs)
    always @(posedge clk) begin
        if (rst) begin
            s_out <= 4'd0;  cout_out <= 1'b0;
        end else begin
            s_out <= s_w;   cout_out <= cout_w;
        end
    end
endmodule