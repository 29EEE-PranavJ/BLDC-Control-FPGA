// ============================================================================
// vedic_mult8x8.v
// 8-bit x 8-bit unsigned Vedic multiplier, built recursively from four
// vedic_mult4x4 blocks, same "vertically and crosswise" combination as the
// 4x4 stage, one level up:
//
//   a = {aH,aL}, b = {bH,bL}   (aH,aL,bH,bL each 4 bits)
//   a*b = aL.bL + (aL.bH + aH.bL)<<4 + aH.bH<<8
//
// This is the arithmetic core of the PI controller's gain-multiply stage in
// the D-SPIN BLDC drive - offloaded to the ForgeFPGA on the Shrike-Fi board.
// Combination stage uses 16-bit Kogge-Stone adders throughout.
// Verified exhaustively (all 65,536 input pairs) against behavioral a*b
// before this RTL was written.
// ============================================================================
module vedic_mult8x8 (
    input  [7:0] a,
    input  [7:0] b,
    output [15:0] p
);

    wire [3:0] aH = a[7:4], aL = a[3:0];
    wire [3:0] bH = b[7:4], bL = b[3:0];

    wire [7:0] p_ll, p_lh, p_hl, p_hh;

    vedic_mult4x4 u_ll (.a(aL), .b(bL), .p(p_ll));
    vedic_mult4x4 u_lh (.a(aL), .b(bH), .p(p_lh));
    vedic_mult4x4 u_hl (.a(aH), .b(bL), .p(p_hl));
    vedic_mult4x4 u_hh (.a(aH), .b(bH), .p(p_hh));

    // cross = p_lh + p_hl  (weight 2^4)
    wire [15:0] cross;
    kogge_stone_adder #(.WIDTH(16)) u_cross (
        .a   ({8'b0, p_lh}),
        .b   ({8'b0, p_hl}),
        .cin (1'b0),
        .sum (cross),
        .cout()
    );

    // stage1 = p_ll + (cross << 4)
    wire [15:0] stage1;
    kogge_stone_adder #(.WIDTH(16)) u_stage1 (
        .a   ({8'b0, p_ll}),
        .b   (cross << 4),
        .cin (1'b0),
        .sum (stage1),
        .cout()
    );

    // final = stage1 + (p_hh << 8)
    kogge_stone_adder #(.WIDTH(16)) u_final (
        .a   (stage1),
        .b   ({p_hh, 8'b0}),
        .cin (1'b0),
        .sum (p),
        .cout()
    );

endmodule
