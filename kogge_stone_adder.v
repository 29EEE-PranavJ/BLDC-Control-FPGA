// ============================================================================
// kogge_stone_adder.v
// Parameterized N-bit Kogge-Stone parallel-prefix adder.
//
// Kogge-Stone computes all carries in O(log2(N)) stages using generate (G)
// and propagate (P) signals combined via the prefix operator:
//   (G,P) o (G',P') = (G' | (P' & G), P' & P)
// This gives O(log2 N) logic depth instead of O(N) for a ripple-carry adder,
// at the cost of more wiring/fan-out - the standard fast-adder trade-off.
//
// The prefix network below is logically correct for any WIDTH, but is only
// the area/depth-optimal textbook structure when WIDTH is a power of 2 -
// every instance in this design uses a power-of-2 WIDTH for that reason.
// ============================================================================
module kogge_stone_adder #(
    parameter WIDTH = 8
) (
    input  [WIDTH-1:0] a,
    input  [WIDTH-1:0] b,
    input               cin,
    output [WIDTH-1:0] sum,
    output              cout
);

    localparam STAGES = $clog2(WIDTH);

    // Stage 0: bitwise generate/propagate
    wire [WIDTH-1:0] g0, p0;
    assign g0 = a & b;
    assign p0 = a ^ b;

    // g_stage[k][i], p_stage[k][i] hold the prefix (G,P) pair for the group
    // ending at bit i after stage k has been applied.
    wire [WIDTH-1:0] g_stage [0:STAGES];
    wire [WIDTH-1:0] p_stage [0:STAGES];

    assign g_stage[0] = g0;
    assign p_stage[0] = p0;

    genvar s, i;
    generate
        for (s = 0; s < STAGES; s = s + 1) begin : STAGE
            for (i = 0; i < WIDTH; i = i + 1) begin : BIT
                localparam integer SHIFT = 1 << s;
                if (i >= SHIFT) begin : COMBINE
                    // (G,P) o (G',P') = (G | (P & G'), P & P')
                    assign g_stage[s+1][i] = g_stage[s][i] | (p_stage[s][i] & g_stage[s][i-SHIFT]);
                    assign p_stage[s+1][i] = p_stage[s][i] & p_stage[s][i-SHIFT];
                end else begin : PASS
                    assign g_stage[s+1][i] = g_stage[s][i];
                    assign p_stage[s+1][i] = p_stage[s][i];
                end
            end
        end
    endgenerate

    // Final carries: carry into bit i (from cin) is g_stage[STAGES][i-1] OR'd
    // with the propagated cin. We fold cin in by treating it as carry generate
    // at position -1.
    wire [WIDTH-1:0] carry_into_bit;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : CARRY
            if (i == 0) begin
                assign carry_into_bit[i] = cin;
            end else begin
                assign carry_into_bit[i] = g_stage[STAGES][i-1] | (p_stage[STAGES][i-1] & cin);
            end
        end
    endgenerate

    assign sum  = p0 ^ carry_into_bit;
    assign cout = g_stage[STAGES][WIDTH-1] | (p_stage[STAGES][WIDTH-1] & cin);

endmodule
