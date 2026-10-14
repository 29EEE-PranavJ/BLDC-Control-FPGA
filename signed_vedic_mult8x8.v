// ============================================================================
// signed_vedic_mult8x8.v
// Signed (two's complement) 8x8 -> 16 multiply, built around the unsigned
// vedic_mult8x8 core via sign-magnitude conversion:
//   1. Take the sign bit of each operand, negate (two's complement) if set,
//      to get unsigned magnitudes.
//   2. Multiply magnitudes with vedic_mult8x8.
//   3. XOR the input sign bits to get the result sign; negate the magnitude
//      product (two's complement) if the result should be negative.
// Negation uses the Kogge-Stone adder (invert + add 1) to stay consistent
// with the rest of the datapath rather than relying on a separate adder type.
// ============================================================================
module signed_vedic_mult8x8 (
    input  signed [7:0] a,
    input  signed [7:0] b,
    output signed [15:0] p
);

    wire sign_a = a[7];
    wire sign_b = b[7];
    wire result_sign = sign_a ^ sign_b;

    // magnitude(a) = sign_a ? (~a + 1) : a   -- via Kogge-Stone adder
    wire [7:0] mag_a, mag_b;
    wire [7:0] mag_a_neg;

    kogge_stone_adder #(.WIDTH(8)) u_neg_a (
        .a   (~a),
        .b   (8'b0),
        .cin (1'b1),
        .sum (mag_a_neg),
        .cout()
    );
    assign mag_a = sign_a ? mag_a_neg : a;

    wire [7:0] mag_b_neg;
    kogge_stone_adder #(.WIDTH(8)) u_neg_b (
        .a   (~b),
        .b   (8'b0),
        .cin (1'b1),
        .sum (mag_b_neg),
        .cout()
    );
    assign mag_b = sign_b ? mag_b_neg : b;

    wire [15:0] mag_product;
    vedic_mult8x8 u_mag_mult (
        .a (mag_a),
        .b (mag_b),
        .p (mag_product)
    );

    // negate the 16-bit magnitude product if the result should be negative
    wire [15:0] mag_product_neg;
    kogge_stone_adder #(.WIDTH(16)) u_neg_result (
        .a   (~mag_product),
        .b   (16'b0),
        .cin (1'b1),
        .sum (mag_product_neg),
        .cout()
    );

    assign p = result_sign ? mag_product_neg : mag_product;

endmodule
