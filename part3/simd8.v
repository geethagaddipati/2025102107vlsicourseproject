// ============================================================================
// Part III Q1 - SIMD-Reconfigurable 8-bit Adder (behavioural)
// geetha-2025102107
//
//   Two instances of cla4 (CLA0 = bits 3..0, CLA1 = bits 7..4) and a carry-gating cell
//       cin1 = c4 AND (NOT simd_mode)
//   simd_mode = 0 : one 8-bit adder          {cout, s} = a + b + cin
//   simd_mode = 1 : two independent 4-bit adders
//                   {cout0, s[3:0]} = a[3:0] + b[3:0] + cin
//                   {cout , s[7:4]} = a[7:4] + b[7:4]          (inter-block carry forced to 0)
//
//   simd8_cla : combinational datapath
//   simd8_top : registered version (input / output registers, as in the layout)
//   needs cla4.v
// ============================================================================
`timescale 1ns / 1ps

module carry_gate (
    input  wire c4,
    input  wire simd_mode,
    output reg  cin1
);
    always @(*) begin
        if (simd_mode) cin1 = 1'b0;   // dual 4-bit mode : block the carry
        else           cin1 = c4;     // 8-bit mode      : propagate the carry
    end
endmodule


module simd8_cla (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    input  wire       simd_mode,
    output wire [7:0] s,
    output wire       cout0,      // carry out of CLA0 (bit 3 -> bit 4)
    output wire       cout        // carry out of CLA1 (c8)
);
    wire c4, cin1;

    cla4       u_cla0 (.a(a[3:0]), .b(b[3:0]), .cin(cin),  .s(s[3:0]), .cout(c4));
    carry_gate u_gate (.c4(c4), .simd_mode(simd_mode), .cin1(cin1));
    cla4       u_cla1 (.a(a[7:4]), .b(b[7:4]), .cin(cin1), .s(s[7:4]), .cout(cout));

    assign cout0 = c4;
endmodule


module simd8_top (
    input  wire       clk,
    input  wire       rst,         // synchronous, active-high
    input  wire       simd_mode,   // static configuration input (not registered, as in the layout)
    input  wire [7:0] a_in,
    input  wire [7:0] b_in,
    input  wire       cin_in,
    output reg  [7:0] s_out,
    output reg        cout0_out,
    output reg        cout_out
);
    reg  [7:0] a_r, b_r;
    reg        cin_r;
    wire [7:0] s_w;
    wire       cout0_w, cout_w;

    // input registers (17 DFFs)
    always @(posedge clk) begin
        if (rst) begin
            a_r <= 8'd0;  b_r <= 8'd0;  cin_r <= 1'b0;
        end else begin
            a_r <= a_in;  b_r <= b_in;  cin_r <= cin_in;
        end
    end

    simd8_cla u_dp (.a(a_r), .b(b_r), .cin(cin_r), .simd_mode(simd_mode),
                    .s(s_w), .cout0(cout0_w), .cout(cout_w));

    // output registers (10 DFFs)
    always @(posedge clk) begin
        if (rst) begin
            s_out <= 8'd0;  cout0_out <= 1'b0;  cout_out <= 1'b0;
        end else begin
            s_out <= s_w;   cout0_out <= cout0_w;  cout_out <= cout_w;
        end
    end
endmodule