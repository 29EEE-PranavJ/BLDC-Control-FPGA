// ============================================================================
// vedic_mult2x2.v
// Base case of the Urdhva-Tiryagbhyam ("vertically and crosswise") sutra.
// 2-bit x 2-bit unsigned multiply -> 4-bit product, built from bit-level
// AND gates and half adders (no recursion below this point).
//
//   a = a1 a0,  b = b1 b0
//   p0 = a0.b0
//   p1 = (a1.b0) xor (a0.b1)               [with carry c1]
//   p2 = (a1.b1) xor c1                    [with carry c2]
//   p3 = c2
// ============================================================================
module vedic_mult2x2 (
    input  [1:0] a,
    input  [1:0] b,
    output [3:0] p
);

    wire a0 = a[0], a1 = a[1];
    wire b0 = b[0], b1 = b[1];

    wire p0 = a0 & b0;

    // half adder 1: cross terms a1.b0 and a0.b1
    wire cross0 = a1 & b0;
    wire cross1 = a0 & b1;
    wire p1     = cross0 ^ cross1;
    wire c1     = cross0 & cross1;

    // half adder 2: a1.b1 with carry-in c1
    wire diag   = a1 & b1;
    wire p2     = diag ^ c1;
    wire c2     = diag & c1;

    wire p3 = c2;

    assign p = {p3, p2, p1, p0};

endmodule
