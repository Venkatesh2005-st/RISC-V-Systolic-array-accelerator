// =============================================================================
// Data_Memory.v  –  Synchronous BRAM-inferred data memory
//
// CHANGES FROM ORIGINAL:
//   1. Word-aligned addressing: use A[31:2] for both read and write.
//      The original used the full A as a word index, which works only if
//      the CPU always passes a word-aligned address.  Using A[31:2]
//      explicitly strips the byte-offset bits, making SW/LW correct for
//      any byte address (matches RISC-V memory model).
//   2. Synchronous (registered) read output:
//      – RD is declared as 'reg' and driven by a clocked always block.
//      – The registered read output is the standard Xilinx BRAM template
//        (READ_FIRST / single-port) — Vivado will infer RAMB36/RAMB18.
//      – RD becomes valid one cycle AFTER the address is presented.
//   3. The single always block handles both write (when WE=1) and the
//      registered read on every cycle (READ_FIRST mode: read old data).
//
// TIMING IMPACT:
//   ReadData is now valid in the WB stage (one extra cycle vs original).
//   Memory_Cycle.v and Writeback_Cycle.v are updated to route the BRAM
//   output (ReadData_dmem wire from memory_cycle) directly into the WB
//   mux, bypassing the MEM/WB pipeline register for ReadData.
//
// Port list: UNCHANGED  (clk, rst, WE, WD, A, RD)
// =============================================================================

module Data_Memory(clk, rst, WE, WD, A, RD);

    input         clk, rst, WE;
    input  [31:0] A, WD;
    output reg [31:0] RD;           // reg: driven by clocked always block

    // 1 K × 32-bit word-addressable memory array
    reg [31:0] mem [1023:0];

    // -----------------------------------------------------------------------
    // Synchronous write + synchronous READ_FIRST read  →  infers Block RAM
    //
    //   – Write: on rising edge when WE=1, write WD to word address A[31:2].
    //   – Read : on every rising edge, capture mem[A[31:2]] into RD.
    //     (READ_FIRST: old data is read even on a write cycle.)
    //   – Reset: RD is cleared to 0 when rst is de-asserted (active-low).
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (~rst) begin
            RD <= 32'h00000000;             // clear output on reset
        end else begin
            if (WE)
                mem[A[31:2]] <= WD;         // word-aligned write
            RD <= mem[A[31:2]];             // registered read (BRAM output reg)
        end
    end

    // Pre-load data memory with matrix values
    initial begin
        mem[0] = 32'h00000000;
        mem[1] = 32'h00070401;
        mem[2] = 32'h00030201;
        mem[3] = 32'h00080502;
        mem[4] = 32'h00060504;
        mem[5] = 32'h00090603;
        mem[6] = 32'h00090807;
    end

endmodule
