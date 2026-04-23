// =============================================================================
// Instruction_Memory.v  –  BRAM-compatible instruction memory
//
// BRAM INFERENCE STRATEGY (Xilinx UG901 cross-hierarchy RAM pattern):
//   The module port list is UNCHANGED (no clk port allowed).
//   Vivado infers BRAM by tracing the registered read pattern across the
//   module boundary into fetch_cycle.v, where InstrF_reg clocks this
//   combinational output on every rising edge — that FF becomes the
//   BRAM output register (READ_FIRST mode).
//
// CHANGES FROM ORIGINAL:
//   1. Word-aligned read index: A[31:2]  (byte address → word address).
//      The original assign already used A[31:2]; this is confirmed correct.
//   2. Active-low reset forces RD = 0 (NOP / bubble).
//
// Port list: UNCHANGED  (rst, A, RD)
// =============================================================================

module Instruction_Memory(rst, A, RD);

    input         rst;
    input  [31:0] A;
    output [31:0] RD;

    // 1 K × 32-bit word-addressable memory array
    reg [31:0] mem [1023:0];

    // Combinational read with word-aligned addressing.
    // fetch_cycle's InstrF_reg provides the clocking that completes BRAM inference.
    assign RD = (~rst) ? 32'h00000000 : mem[A[31:2]];   // [31:2] = word address

    // Load program at simulation/synthesis elaboration time
    initial begin
        $readmemh("memfile.hex", mem);
    end

endmodule
