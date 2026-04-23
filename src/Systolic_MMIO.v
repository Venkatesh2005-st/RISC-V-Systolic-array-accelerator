// =============================================================================
// Systolic_MMIO.v  –  Memory-mapped I/O wrapper for 3×3 systolic array
//
// CHANGES FROM ORIGINAL:
//   1. Word-aligned address decoding:
//      SW/LW instructions produce byte addresses.  The ALU result is a
//      byte address, so MMIO registers at byte addresses 4096..4140
//      correspond to word indices 1024..1035.  Address comparison now
//      uses A[31:2] (word index) to be consistent with Data_Memory and
//      to correctly decode any byte address the CPU generates.
//
//      Original word indices → new word-address expressions:
//        1024  → 10-bit word addr 1024  (byte addr 4096 → A[31:2]=1024)
//        1025  → word addr 1025
//        1026  → word addr 1026
//        1027..1035 → word addr 1027..1035
//
//   2. One-cycle registered read output:
//      The original RD was driven combinationally (always @(*)).
//      Data_Memory now has 1-cycle BRAM read latency, so all memory
//      reads (including MMIO) must present data one cycle after the
//      address.  RD_comb captures the combinational decode and
//      RD_reg registers it on the rising clock edge.  The module
//      output RD is driven from RD_reg.
//
//      Memory_Cycle.v routes ReadData_mmio (= RD_reg) directly into
//      the WB mux — same path as the BRAM output — so both latencies
//      are identical.
//
// Port list: UNCHANGED
// =============================================================================

`timescale 1ns / 1ps

module Systolic_MMIO (
    input         clk,
    input         rst,
    input         WE,
    input  [31:0] A,
    input  [31:0] WD,
    output reg [31:0] RD               // registered output for 1-cycle latency
);

    reg  global_en;
    reg  [23:0] a_rows_flat;
    reg  [23:0] b_cols_flat;
    wire [(9*16)-1:0] psums_flat;

    wire rst_active_high = ~rst;

    // Systolic array instance – unchanged
    systolic_final systolic_mac (
        .clk        (clk),
        .rst        (rst_active_high),
        .global_en  (global_en),
        .a_rows_flat(a_rows_flat),
        .b_cols_flat(b_cols_flat),
        .psums_flat (psums_flat)
    );

    // -----------------------------------------------------------------------
    // Word-aligned address: strip byte-offset bits
    // -----------------------------------------------------------------------
    wire [29:0] word_addr = A[31:2];   // word address used for all decoding

    // -----------------------------------------------------------------------
    // MMIO Write Logic  –  unchanged except uses word_addr
    // -----------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            global_en    <= 1'b0;
            a_rows_flat  <= 24'b0;
            b_cols_flat  <= 24'b0;
        end else if (WE) begin
            if      (word_addr == 30'd1024) global_en   <= WD[0];
            else if (word_addr == 30'd1025) a_rows_flat <= WD[23:0];
            else if (word_addr == 30'd1026) b_cols_flat <= WD[23:0];
        end
    end

    // -----------------------------------------------------------------------
    // Combinational read decode (internal wire)
    // -----------------------------------------------------------------------
    reg [31:0] RD_comb;

    always @(*) begin
        RD_comb = 32'b0;
        if      (word_addr == 30'd1024) RD_comb = {31'b0, global_en};
        else if (word_addr == 30'd1025) RD_comb = {8'b0,  a_rows_flat};
        else if (word_addr == 30'd1026) RD_comb = {8'b0,  b_cols_flat};
        else if (word_addr >= 30'd1027 && word_addr <= 30'd1035) begin
            case (word_addr - 30'd1027)
                0: RD_comb = {16'b0, psums_flat[15:0]};
                1: RD_comb = {16'b0, psums_flat[31:16]};
                2: RD_comb = {16'b0, psums_flat[47:32]};
                3: RD_comb = {16'b0, psums_flat[63:48]};
                4: RD_comb = {16'b0, psums_flat[79:64]};
                5: RD_comb = {16'b0, psums_flat[95:80]};
                6: RD_comb = {16'b0, psums_flat[111:96]};
                7: RD_comb = {16'b0, psums_flat[127:112]};
                8: RD_comb = {16'b0, psums_flat[143:128]};
                default: RD_comb = 32'b0;
            endcase
        end
    end

    // -----------------------------------------------------------------------
    // 1-cycle registered read output  –  matches BRAM read latency
    // RD is registered on the rising edge so that memory_cycle.v sees
    // MMIO and BRAM data at the same pipeline stage (WB stage).
    // -----------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst)
            RD <= 32'b0;
        else
            RD <= RD_comb;             // register combinational decode by 1 cycle
    end

endmodule
