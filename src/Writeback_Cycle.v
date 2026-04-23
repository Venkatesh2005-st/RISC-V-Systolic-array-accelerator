// =============================================================================
// Writeback_Cycle.v  –  WB stage result mux
//
// CHANGES FROM ORIGINAL:  None to logic.
//
// CONTEXT (why this file is included in the BRAM update):
//   ReadDataW now arrives from the BRAM/MMIO output register (via
//   memory_cycle's direct wire assignment) rather than from a second
//   pipeline register in memory_cycle.  The WB mux below is therefore
//   presented with valid LW data at exactly the right cycle with no
//   change required here.
//
//   ResultSrcW = 0 → select ALU result  (R-type, I-type, S-type, B-type)
//   ResultSrcW = 1 → select ReadDataW   (LW: data from BRAM/MMIO)
//
// Port list: UNCHANGED
// =============================================================================

module writeback_cycle(clk, rst, ResultSrcW, PCPlus4W, ALU_ResultW, ReadDataW, ResultW);

    // I/O – identical to original
    input         clk, rst, ResultSrcW;
    input  [31:0] PCPlus4W, ALU_ResultW, ReadDataW;
    output [31:0] ResultW;

    // Result mux: selects between ALU result and memory read data
    // ReadDataW is now the registered BRAM/MMIO output (1-cycle latency
    // absorbed inside Data_Memory / Systolic_MMIO), so no timing change
    // is needed at this mux.
    Mux result_mux (
        .a(ALU_ResultW),    // ResultSrcW = 0: ALU result
        .b(ReadDataW),      // ResultSrcW = 1: BRAM / MMIO read data (LW)
        .s(ResultSrcW),
        .c(ResultW)
    );

endmodule
