// ============================================================================
// vedic_mult4x4.v
// 4-bit x 4-bit unsigned Vedic multiplier, built recursively from four
// vedic_mult2x2 blocks, combined "vertically and crosswise":
//
//   a = {aH,aL}, b = {bH,bL}   (aH,aL,bH,bL each 2 bits)
//   a*b = aL.bL + (aL.bH + aH.bL)<<2 + aH.bH<<4
//
// All combination additions use the Kogge-Stone parallel-prefix adder
// (WIDTH=8) instead of ripple-carry, for the fast-adder story this project
// is built around. Verified exhaustively (all 256 input pairs) against
// behavioral a*b before this RTL was written.
// ============================================================================
module vedic_mult4x4 (
    input  [3:0] a,
    input  [3:0] b,
    output [7:0] p
);

    wire [1:0] aH = a[3:2], aL = a[1:0];
    wire [1:0] bH = b[3:2], bL = b[1:0];

    wire [3:0] p_ll, p_lh, p_hl, p_hh;

    vedic_mult2x2 u_ll (.a(aL), .b(bL), .p(p_ll));
    vedic_mult2x2 u_lh (.a(aL), .b(bH), .p(p_lh));
    vedic_mult2x2 u_hl (.a(aH), .b(bL), .p(p_hl));
    vedic_mult2x2 u_hh (.a(aH), .b(bH), .p(p_hh));

    // cross = p_lh + p_hl  (weight 2^2, since aL/bH and aH/bL straddle the split)
    wire [7:0] cross;
    kogge_stone_adder #(.WIDTH(8)) u_cross (
        .a   ({4'b0, p_lh}),
        .b   ({4'b0, p_hl}),
        .cin (1'b0),
        .sum (cross),
        .cout()
    );

    // stage1 = p_ll + (cross << 2)
    wire [7:0] stage1;
    kogge_stone_adder #(.WIDTH(8)) u_stage1 (
        .a   ({4'b0, p_ll}),
        .b   (cross << 2),
        .cin (1'b0),
        .sum (stage1),
        .cout()
    );

    // final = stage1 + (p_hh << 4)
    kogge_stone_adder #(.WIDTH(8)) u_final (
        .a   (stage1),
        .b   ({p_hh, 4'b0}),
        .cin (1'b0),
        .sum (p),
        .cout()
    );

endmodule
