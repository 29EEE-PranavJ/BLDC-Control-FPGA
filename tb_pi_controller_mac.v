// ============================================================================
// tb_pi_controller_mac.v
// Self-checking testbench:
//   1. Exhaustively checks vedic_mult2x2 (all 16 combinations)
//   2. Randomly checks vedic_mult8x8 against behavioral a*b (unsigned)
//   3. Randomly checks signed_vedic_mult8x8 against behavioral a*b (signed)
//   4. Runs a few directed cycles through pi_controller_mac and checks
//      pi_out against a behavioral P+I model
//
// Run with:
//   iverilog -o sim kogge_stone_adder.v vedic_mult2x2.v vedic_mult4x4.v \
//       vedic_mult8x8.v signed_vedic_mult8x8.v pi_controller_mac.v \
//       tb_pi_controller_mac.v
//   vvp sim
// ============================================================================
`timescale 1ns/1ps

module tb_pi_controller_mac;

    integer errors = 0;
    integer i;

    // ---------------- Test 1: vedic_mult2x2, exhaustive --------------------
    reg  [1:0] a2, b2;
    wire [3:0] p2;
    vedic_mult2x2 dut2 (.a(a2), .b(b2), .p(p2));

    // ---------------- Test 2: vedic_mult8x8, random -------------------------
    reg  [7:0] a8, b8;
    wire [15:0] p8;
    vedic_mult8x8 dut8 (.a(a8), .b(b8), .p(p8));

    // ---------------- Test 3: signed_vedic_mult8x8, random ------------------
    reg  signed [7:0] as8, bs8;
    wire signed [15:0] ps8;
    signed_vedic_mult8x8 dut_s8 (.a(as8), .b(bs8), .p(ps8));

    // ---------------- Test 4: pi_controller_mac, directed --------------------
    reg clk = 0;
    reg rst_n;
    reg enable;
    reg signed [7:0] error_in;
    reg [7:0] kp, ki;
    wire signed [17:0] pi_out;
    wire signed [15:0] integral_reg;

    pi_controller_mac #(.INTEGRAL_WIDTH(16)) dut_pi (
        .clk(clk), .rst_n(rst_n), .enable(enable),
        .error(error_in), .kp(kp), .ki(ki),
        .pi_out(pi_out), .integral_reg(integral_reg)
    );

    always #5 clk = ~clk;

    // behavioral reference model, mirrored cycle-by-cycle against the DUT
    reg signed [15:0] ref_integral;
    reg signed [17:0] ref_pi_out;

    task check_pi_cycle;
        begin
            @(posedge clk);
            #1; // settle
            ref_integral = ref_integral + $signed({{8{error_in[7]}}, error_in});
            ref_pi_out   = (error_in * $signed({1'b0, kp[6:0]}))
                         + (ref_integral[15:8] * $signed({1'b0, ki[6:0]}));
            #9; // wait for DUT registers to update on this same clk edge
            if (integral_reg !== ref_integral)
                begin errors = errors + 1;
                $display("FAIL integral: got %0d expected %0d (error=%0d)", integral_reg, ref_integral, error_in); end
            if (pi_out !== ref_pi_out)
                begin errors = errors + 1;
                $display("FAIL pi_out: got %0d expected %0d (error=%0d kp=%0d ki=%0d)", pi_out, ref_pi_out, error_in, kp, ki); end
        end
    endtask

    initial begin
        // ---- Test 1: exhaustive 2x2 ----
        for (i = 0; i < 16; i = i + 1) begin
            a2 = i[1:0]; b2 = i[3:2];
            #1;
            if (p2 !== (a2 * b2)) begin
                errors = errors + 1;
                $display("FAIL vedic_mult2x2: a=%0d b=%0d got=%0d expected=%0d", a2, b2, p2, a2*b2);
            end
        end
        $display("Test 1 (vedic_mult2x2 exhaustive) complete.");

        // ---- Test 2: random 8x8 unsigned ----
        for (i = 0; i < 2000; i = i + 1) begin
            a8 = $random; b8 = $random;
            #1;
            if (p8 !== (a8 * b8)) begin
                errors = errors + 1;
                $display("FAIL vedic_mult8x8: a=%0d b=%0d got=%0d expected=%0d", a8, b8, p8, a8*b8);
            end
        end
        $display("Test 2 (vedic_mult8x8 random x2000) complete.");

        // ---- Test 3: random 8x8 signed ----
        for (i = 0; i < 2000; i = i + 1) begin
            as8 = $random; bs8 = $random;
            #1;
            if (ps8 !== (as8 * bs8)) begin
                errors = errors + 1;
                $display("FAIL signed_vedic_mult8x8: a=%0d b=%0d got=%0d expected=%0d", as8, bs8, ps8, as8*bs8);
            end
        end
        $display("Test 3 (signed_vedic_mult8x8 random x2000) complete.");

        // ---- Test 4: pi_controller_mac directed cycles ----
        rst_n = 0; enable = 0; error_in = 0; kp = 8'd20; ki = 8'd5;
        ref_integral = 0; ref_pi_out = 0;
        @(posedge clk); #1; rst_n = 1;

        enable = 1;
        error_in = 8'sd10;  check_pi_cycle;
        error_in = 8'sd10;  check_pi_cycle;
        error_in = -8'sd5;  check_pi_cycle;
        error_in = 8'sd0;   check_pi_cycle;
        error_in = -8'sd20; check_pi_cycle;
        error_in = 8'sd15;  check_pi_cycle;
        $display("Test 4 (pi_controller_mac directed) complete.");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("%0d TEST(S) FAILED", errors);

        $finish;
    end

endmodule
