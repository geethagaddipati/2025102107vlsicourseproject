// ============================================================================
// Part III Q1 - Testbench : 4-bit CLA
// geetha-2025102107
//
// TEST 1 : EXHAUSTIVE check of the combinational adder cla4
//          all 2^9 = 512 combinations of A(4), B(4), cin  ->  {cout,S} must equal A+B+cin
// TEST 2 : DIRECTED vectors through the registered circuit cla4_top (Fig. 1(i))
//          inputs applied at the falling edge, result appears 2 clock edges later
//          (input register -> adder -> output register); each result is checked automatically
//
// Waveform : the signal "label" shows which test vector is being applied (show it as ASCII)
// ============================================================================
`timescale 1ns / 1ps

module tb_cla4;
    // ---------------- combinational DUT ----------------
    reg  [3:0] a, b;
    reg        cin;
    wire [3:0] s;
    wire       cout;
    cla4 dut_comb (.a(a), .b(b), .cin(cin), .s(s), .cout(cout));

    // ---------------- registered DUT (Fig. 1(i)) ----------------
    reg        clk = 1'b0, rst = 1'b1;
    reg  [3:0] a_in = 4'd0, b_in = 4'd0;
    reg        cin_in = 1'b0;
    wire [3:0] s_out;
    wire       cout_out;
    cla4_top dut_reg (.clk(clk), .rst(rst), .a_in(a_in), .b_in(b_in), .cin_in(cin_in),
                      .s_out(s_out), .cout_out(cout_out));

    always #5 clk = ~clk;                     // 100 MHz simulation clock

    // ---------------- directed vectors ----------------
    localparam N = 14;
    reg [3:0]    va [0:N-1];
    reg [3:0]    vb [0:N-1];
    reg          vc [0:N-1];
    reg [8*28:1] vl [0:N-1];
    reg [8*28:1] label;                       // shown in the waveform

    integer i, k, errors, errors_reg;
    reg [4:0] expected;

    initial begin
        //  A       B       cin   description
        va[0]=4'hF; vb[0]=4'h0; vc[0]=0; vl[0] ="worst case: A=F B=0 c0=0";
        va[1]=4'hF; vb[1]=4'h0; vc[1]=1; vl[1] ="WORST CASE c0 0->1";
        va[2]=4'hF; vb[2]=4'h0; vc[2]=0; vl[2] ="worst case c0 1->0";
        va[3]=4'hF; vb[3]=4'h0; vc[3]=1; vl[3] ="WORST CASE c0 0->1 again";
        va[4]=4'hF; vb[4]=4'h1; vc[4]=0; vl[4] ="carry generated at bit 0";
        va[5]=4'h0; vb[5]=4'h0; vc[5]=0; vl[5] ="all zero";
        va[6]=4'h5; vb[6]=4'h3; vc[6]=0; vl[6] ="5+3 = 8";
        va[7]=4'h9; vb[7]=4'h7; vc[7]=1; vl[7] ="9+7+1 = 17";
        va[8]=4'hF; vb[8]=4'hF; vc[8]=1; vl[8] ="maximum 15+15+1 = 31";
        va[9]=4'h6; vb[9]=4'hA; vc[9]=0; vl[9] ="6+10 = 16";
        va[10]=4'h0; vb[10]=4'hF; vc[10]=1; vl[10]="0+15+1 = 16";
        va[11]=4'h8; vb[11]=4'h8; vc[11]=1; vl[11]="8+8+1 = 17 (g3)";
        va[12]=4'hC; vb[12]=4'h3; vc[12]=1; vl[12]="12+3+1 = 16 (full ripple)";
        va[13]=4'hA; vb[13]=4'h5; vc[13]=0; vl[13]="10+5 = 15 (all propagate)";
    end

    initial begin
        $dumpfile("tb_cla4.vcd");
        $dumpvars(0, tb_cla4);
        errors = 0; errors_reg = 0;
        label = "TEST 1 : exhaustive (512)";

        // ================= TEST 1 : exhaustive =================
        a = 0; b = 0; cin = 0;
        for (i = 0; i < 512; i = i + 1) begin
            {b, a, cin} = i[8:0];
            #1;
            expected = a + b + cin;
            if ({cout, s} !== expected) begin
                errors = errors + 1;
                $display("ERROR (comb): A=%h B=%h cin=%b -> cout,S=%b,%h expected %b,%h",
                         a, b, cin, cout, s, expected[4], expected[3:0]);
            end
        end
        $display("TEST 1 : exhaustive check of cla4, 512 vectors, errors = %0d", errors);

        // ================= TEST 2 : registered circuit =================
        @(negedge clk); @(negedge clk);
        rst = 1'b0;
        for (k = 0; k < N + 2; k = k + 1) begin
            @(negedge clk);
            if (k >= 2) begin                                  // result of vector k-2
                expected = va[k-2] + vb[k-2] + vc[k-2];
                if ({cout_out, s_out} !== expected) begin
                    errors_reg = errors_reg + 1;
                    $display("ERROR (reg): vector %0d A=%h B=%h cin=%b -> cout,S=%b,%h expected %b,%h",
                             k-2, va[k-2], vb[k-2], vc[k-2], cout_out, s_out, expected[4], expected[3:0]);
                end else
                    $display("vector %2d : A=%h B=%h cin=%b -> Cout=%b S=%b  (%0s) OK",
                             k-2, va[k-2], vb[k-2], vc[k-2], cout_out, s_out, vl[k-2]);
            end
            if (k < N) begin
                a_in = va[k]; b_in = vb[k]; cin_in = vc[k]; label = vl[k];
            end else
                label = "end";
        end
        $display("TEST 2 : registered circuit (Fig. 1(i)), %0d vectors, errors = %0d", N, errors_reg);

        if (errors == 0 && errors_reg == 0)
            $display("===== 4-bit CLA : ALL TESTS PASSED =====");
        else
            $display("===== 4-bit CLA : FAILED =====");
        #20 $finish;
    end
endmodule