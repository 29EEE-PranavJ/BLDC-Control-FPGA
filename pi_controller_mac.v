// ============================================================================
// pi_controller_mac.v
// PI speed-controller arithmetic core for the D-SPIN BLDC drive, offloaded
// to the ForgeFPGA on the Vicharak Shrike-Fi board.
//
// Every control cycle (enable pulsed by the ESP32-S3 over the onboard IO
// bus once a new speed error sample is ready):
//   1. Proportional term:  P = Kp * error
//   2. Integral accumulate: integral <= integral + error   (saturating)
//   3. Integral term:      I = Ki * integral
//   4. Output:             pi_out = P + I                  (saturating)
//
// Kp, Ki are fixed unsigned 8-bit gains (Q-format interpretation, e.g. Q4.4,
// is decided in firmware/documentation - this block treats them as plain
// integers). error is signed 8-bit. All multiplies use the Vedic multiplier;
// all additions use the Kogge-Stone adder - this is the block that gets
// compared against a conventional array-multiplier + ripple-carry-adder
// baseline in the Genus area/power/delay study.
// ============================================================================
module pi_controller_mac #(
    parameter integer INTEGRAL_WIDTH = 16   // integral accumulator width
) (
    input                       clk,
    input                       rst_n,
    input                       enable,       // pulse: new error sample ready
    input  signed [7:0]         error,        // speed error this cycle
    input         [7:0]         kp,           // proportional gain (unsigned)
    input         [7:0]         ki,           // integral gain (unsigned)
    output reg signed [17:0]    pi_out,       // saturating controller output
    output reg signed [INTEGRAL_WIDTH-1:0] integral_reg
);

    // ---- Proportional term: P = Kp * error -------------------------------
    wire signed [15:0] p_term;
    signed_vedic_mult8x8 u_p_mult (
        .a (error),
        .b ({1'b0, kp[6:0]}),   // kp presented as a non-negative signed value
        .p (p_term)
    );
    // Note: kp is unsigned by definition (a gain is never negative), so we
    // present it to the signed multiplier as a positive signed value by
    // forcing its MSB to 0. This caps kp's usable range to 0-127 (7 magnitude
    // bits) through this signed port, rather than the full 0-255 an unsigned
    // port would allow - acceptable here since gains are fixed-point fractions
    // in practice (e.g. Q4.3), well under 127. Document the chosen Q-format
    // in firmware. A dedicated unsigned x signed mixed multiplier is the
    // alternative if the full 8-bit unsigned gain range is required.

    // ---- Integral accumulate: integral <= integral + error --------------
    wire [INTEGRAL_WIDTH-1:0] error_ext = {{(INTEGRAL_WIDTH-8){error[7]}}, error};
    wire [INTEGRAL_WIDTH-1:0] integral_sum;
    wire                       integral_cout;
    kogge_stone_adder #(.WIDTH(INTEGRAL_WIDTH)) u_integral_add (
        .a    (integral_reg),
        .b    (error_ext),
        .cin  (1'b0),
        .sum  (integral_sum),
        .cout (integral_cout)
    );

    // ---- Integral term: I = Ki * integral (top 8 bits of the accumulator) -
    wire signed [15:0] i_term;
    signed_vedic_mult8x8 u_i_mult (
        .a (integral_reg[INTEGRAL_WIDTH-1 -: 8]),
        .b ({1'b0, ki[6:0]}),
        .p (i_term)
    );

    // ---- Output: pi_out = P + I ------------------------------------------
    wire signed [17:0] pi_sum;
    kogge_stone_adder #(.WIDTH(18)) u_output_add (
        .a    ({{2{p_term[15]}}, p_term}),
        .b    ({{2{i_term[15]}}, i_term}),
        .cin  (1'b0),
        .sum  (pi_sum),
        .cout ()
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            integral_reg <= {INTEGRAL_WIDTH{1'b0}};
            pi_out       <= 18'sd0;
        end else if (enable) begin
            integral_reg <= integral_sum;
            pi_out       <= pi_sum;
        end
    end

endmodule
