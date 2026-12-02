// ============================================================================
// Part III Q1 - Testbench : SIMD-Reconfigurable 8-bit Adder
// geetha-2025102107
//
// TEST 1 : EXHAUSTIVE check of the combinational datapath simd8_cla in BOTH modes
//          2 modes x 256 (A) x 256 (B) x 2 (cin) = 262144 vectors
//          simd_mode=0 : {cout, S} = A + B + cin              cout0 = carry out of bits 3..0
//          simd_mode=1 : {cout0, S[3:0]} = A[3:0] + B[3:0] + cin
//                        {cout , S[7:4]} = A[7:4] + B[7:4]    (no carry between the lanes)
// TEST 2 : DIRECTED vectors through the registered circuit simd8_top, switching mode on the fly
//          (worst case, carry across the lane boundary, isolation check, random-like vectors)
//
// Waveform : "label" shows the current test vector (show it as ASCII)
// NOTE : in Vivado use  "run all"  (the exhaustive test takes ~262 us of simulated time)
// ============================================================================
`timescale 1ns / 1ps

module tb_simd8;
    // ---------------- combinational DUT ----------------
    reg  [7:0] a, b;
    reg        cin, mode;
    wire [7:0] s;
    wire       cout0, cout;
    simd8_cla dut_comb (.a(a), .b(b), .cin(cin), .simd_mode(mode),
                        .s(s), .cout0(cout0), .cout(cout));

    // ---------------- registered DUT ----------------
    reg        clk = 1'b0, rst = 1'b1;
    reg        simd_mode = 1'b0;
    reg  [7:0] a_in = 8'd0, b_in = 8'd0;
    reg        cin_in = 1'b0;
    wire [7:0] s_out;
    wire       cout0_out, cout_out;
    simd8_top dut_reg (.clk(clk), .rst(rst), .simd_mode(simd_mode),
                       .a_in(a_in), .b_in(b_in), .cin_in(cin_in),
                       .s_out(s_out), .cout0_out(cout0_out), .cout_out(cout_out));

    always #5 clk = ~clk;

    // expected {cout, cout0, S}
    function [9:0] expect8;
        input [7:0] fa, fb;
        input       fc, fm;
        reg   [4:0] lo, hi;
        begin
            lo = fa[3:0] + fb[3:0] + fc;
            hi = fa[7:4] + fb[7:4] + (fm ? 1'b0 : lo[4]);
            expect8 = {hi[4], lo[4], hi[3:0], lo[3:0]};
        end
    endfunction

    // ---------------- directed vectors ----------------
    localparam N = 16;
    reg [7:0]    va [0:N-1];
    reg [7:0]    vb [0:N-1];
    reg          vc [0:N-1];
    reg          vm [0:N-1];
    reg [8*34:1] vl [0:N-1];
    reg [8*34:1] label;

    initial begin
        // ---- 8-bit mode ----
        va[0]=8'hFF; vb[0]=8'h00; vc[0]=0; vm[0]=0; vl[0] ="M0 worst case A=FF B=00 c0=0";
        va[1]=8'hFF; vb[1]=8'h00; vc[1]=1; vm[1]=0; vl[1] ="M0 WORST CASE c0 0->1 : S=00 C=1";
        va[2]=8'hFF; vb[2]=8'h00; vc[2]=0; vm[2]=0; vl[2] ="M0 worst case c0 1->0";
        va[3]=8'h0F; vb[3]=8'h01; vc[3]=0; vm[3]=0; vl[3] ="M0 carry crosses lanes 0F+01=10";
        va[4]=8'hA5; vb[4]=8'h5A; vc[4]=1; vm[4]=0; vl[4] ="M0 A5+5A+1 = 100";
        va[5]=8'h37; vb[5]=8'hC9; vc[5]=0; vm[5]=0; vl[5] ="M0 37+C9 = 100";
        va[6]=8'h80; vb[6]=8'h80; vc[6]=0; vm[6]=0; vl[6] ="M0 80+80 = 100 (g7)";
        va[7]=8'h12; vb[7]=8'h34; vc[7]=1; vm[7]=0; vl[7] ="M0 12+34+1 = 47";
        // ---- dual 4-bit mode ----
        va[8]=8'hFF; vb[8]=8'h00; vc[8]=0; vm[8]=1; vl[8] ="M1 A=FF B=00 c0=0";
        va[9]=8'hFF; vb[9]=8'h00; vc[9]=1; vm[9]=1; vl[9] ="M1 ISOLATION c0 0->1 : S=F0";
        va[10]=8'h0F; vb[10]=8'h01; vc[10]=0; vm[10]=1; vl[10]="M1 0F+01 : lanes 0,0 cout0=1";
        va[11]=8'h8F; vb[11]=8'h81; vc[11]=0; vm[11]=1; vl[11]="M1 both lanes overflow";
        va[12]=8'h12; vb[12]=8'h34; vc[12]=1; vm[12]=1; vl[12]="M1 1+3 | 2+4+1 : S=47";
        va[13]=8'hF0; vb[13]=8'h0F; vc[13]=1; vm[13]=1; vl[13]="M1 F+0 | 0+F+1 : S=F0";
        va[14]=8'h79; vb[14]=8'h86; vc[14]=0; vm[14]=1; vl[14]="M1 7+8 | 9+6 : S=FF";
        // ---- back to 8-bit mode ----
        va[15]=8'hFF; vb[15]=8'h00; vc[15]=1; vm[15]=0; vl[15]="M0 again FF+00+1 = 100";
    end

    integer i, k, errors, errors_reg;
    reg [9:0] e;

    initial begin
        $dumpfile("tb_simd8.vcd");
        $dumpvars(0, tb_simd8);
        errors = 0; errors_reg = 0;

        // ================= TEST 1 : exhaustive, both modes =================
        $dumpoff;                                  // keep the waveform file small
        label = "TEST 1 : exhaustive both modes";
        a = 0; b = 0; cin = 0; mode = 0;
        for (i = 0; i < 262144; i = i + 1) begin
            {mode, b, a, cin} = i[17:0];
            #1;
            e = expect8(a, b, cin, mode);
            if ({cout, cout0, s} !== e) begin
                errors = errors + 1;
                if (errors < 10)
                    $display("ERROR (comb): mode=%b A=%h B=%h cin=%b -> cout=%b cout0=%b S=%h, expected %b %b %h",
                             mode, a, b, cin, cout, cout0, s, e[9], e[8], e[7:0]);
            end
        end
        $display("TEST 1 : exhaustive check of simd8_cla, 262144 vectors (both modes), errors = %0d", errors);
        $dumpon;

        // ================= TEST 2 : registered circuit, mode switching =================
        @(negedge clk); @(negedge clk);
        rst = 1'b0;
        for (k = 0; k < N + 2; k = k + 1) begin
            @(negedge clk);
            // SIMD_MODE is a static configuration input of the datapath : it must be valid while
            // vector k-1 is held in the input registers (between the next two rising edges)
            if (k >= 1 && k <= N) simd_mode = vm[k-1];
            if (k >= 2) begin                                    // result of vector k-2
                e = expect8(va[k-2], vb[k-2], vc[k-2], vm[k-2]);
                if ({cout_out, cout0_out, s_out} !== e) begin
                    errors_reg = errors_reg + 1;
                    $display("ERROR (reg): vector %0d mode=%b A=%h B=%h cin=%b -> cout=%b cout0=%b S=%h, expected %b %b %h",
                             k-2, vm[k-2], va[k-2], vb[k-2], vc[k-2], cout_out, cout0_out, s_out, e[9], e[8], e[7:0]);
                end else
                    $display("vector %2d : mode=%b A=%h B=%h cin=%b -> cout=%b cout0=%b S=%h  (%0s) OK",
                             k-2, vm[k-2], va[k-2], vb[k-2], vc[k-2], cout_out, cout0_out, s_out, vl[k-2]);
            end
            if (k < N) begin
                a_in = va[k]; b_in = vb[k]; cin_in = vc[k]; label = vl[k];
            end else
                label = "end";
        end
        $display("TEST 2 : registered SIMD adder, %0d vectors with mode switching, errors = %0d", N, errors_reg);

        if (errors == 0 && errors_reg == 0)
            $display("===== SIMD 8-bit adder : ALL TESTS PASSED =====");
        else
            $display("===== SIMD 8-bit adder : FAILED =====");
        #20 $finish;
    end
endmodule