// =============================================================================
// Fetch_Cycle.v  –  IF stage with BRAM instruction-fetch latency handling
//
// BRAM TIMING MODEL:
//   Cycle N  : PCF presented to IMEM address port.
//   Cycle N+1: IMEM drives InstrF (combinational from mem[PCF[31:2]]).
//              InstrF_reg (below) captures InstrF → this FF is the BRAM
//              output register (Vivado infers it into the BRAM primitive).
//
// CHANGES FROM ORIGINAL:
//   1. InstrF_reg now serves a dual purpose:
//        a) It is the BRAM output register (1-cycle read latency).
//        b) It IS the IF/ID pipeline register for the instruction word.
//      Therefore InstrD is assigned directly from InstrF_reg, NOT from
//      a second register stage.  This preserves the 5-stage structure
//      while absorbing the BRAM latency into the existing IF/ID boundary.
//
//   2. PCF_reg and PCPlus4F_reg are retained as the IF/ID pipeline
//      registers for the program counter values.  They still advance
//      one cycle behind PCF so that PCD and PCPlus4D are aligned with
//      InstrD (both delayed by exactly one cycle from the fetch cycle).
//
//   3. No new pipeline stage is introduced; the stage count remains 5.
//
// TIMING (corrected):
//   ┌──────┬─────────────────────────────────────────────────────────┐
//   │Cycle │ IF                    │ ID (= old cycle N IF data)       │
//   ├──────┼───────────────────────┼──────────────────────────────────┤
//   │  N   │ PCF drives IMEM addr  │                                  │
//   │  N+1 │ PCF+4 drives IMEM     │ InstrF_reg = mem[PCF_N]  ✓      │
//   │      │                       │ PCF_reg    = PCF_N        ✓      │
//   └──────┴───────────────────────┴──────────────────────────────────┘
//   InstrD = InstrF_reg, PCD = PCF_reg, PCPlus4D = PCPlus4F_reg — all
//   aligned to the same instruction, one cycle after fetch.
//
// Port list: UNCHANGED
// =============================================================================

module fetch_cycle(clk, rst, PCSrcE, PCTargetE, InstrD, PCD, PCPlus4D);

    // Ports – identical to original
    input          clk, rst;
    input          PCSrcE;
    input  [31:0]  PCTargetE;
    output [31:0]  InstrD;
    output [31:0]  PCD, PCPlus4D;

    // Internal wires
    wire [31:0] PC_F, PCF, PCPlus4F;
    wire [31:0] InstrF;               // combinational IMEM output

    // IF/ID pipeline registers
    // InstrF_reg  : captures IMEM combinational output → acts as BRAM output
    //               register AND the IF/ID instruction register.
    // PCF_reg     : aligns PC with the instruction in InstrF_reg.
    // PCPlus4F_reg: aligns PC+4 with the instruction in InstrF_reg.
    reg [31:0] InstrF_reg;
    reg [31:0] PCF_reg, PCPlus4F_reg;

    // ------------------------------------------------------------------
    // PC select mux:  normal PC+4  or  branch/jump target
    // ------------------------------------------------------------------
    Mux PC_MUX (
        .a  (PCPlus4F),
        .b  (PCTargetE),
        .s  (PCSrcE),
        .c  (PC_F)
    );

    // ------------------------------------------------------------------
    // Program Counter register
    // ------------------------------------------------------------------
    PC_Module Program_Counter (
        .clk    (clk),
        .rst    (rst),
        .PC     (PCF),
        .PC_Next(PC_F)
    );

    // ------------------------------------------------------------------
    // Instruction Memory (combinational lookup, BRAM inferred with reg
    // below acting as the output register)
    // ------------------------------------------------------------------
    Instruction_Memory IMEM (
        .rst(rst),
        .A  (PCF),
        .RD (InstrF)
    );

    // ------------------------------------------------------------------
    // PC+4 adder
    // ------------------------------------------------------------------
    PC_Adder PC_adder (
        .a  (PCF),
        .b  (32'h00000004),
        .c  (PCPlus4F)
    );

    // ------------------------------------------------------------------
    // IF/ID Pipeline Register
    //
    // InstrF_reg is the BRAM output register: it registers the
    // combinational IMEM output (InstrF) on the rising clock edge.
    // Vivado sees the pattern  mem[addr] → FF  and infers Block RAM.
    //
    // REMOVED from original: the second register stage that used to
    // latch InstrF_reg into InstrD.  With BRAM, InstrF_reg IS InstrD.
    // ------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (rst == 1'b0) begin
            InstrF_reg   <= 32'h00000000;   // NOP / bubble on reset
            PCF_reg      <= 32'h00000000;
            PCPlus4F_reg <= 32'h00000000;
        end else begin
            InstrF_reg   <= InstrF;          // BRAM output register (1-cycle latency)
            PCF_reg      <= PCF;             // align PC with captured instruction
            PCPlus4F_reg <= PCPlus4F;        // align PC+4 with captured instruction
        end
    end

    // ------------------------------------------------------------------
    // Output assignments
    // InstrD  : driven directly by InstrF_reg (the BRAM output register).
    //           No second register stage — that would add an extra cycle.
    // PCD     : PCF_reg  (aligned: same cycle as InstrF_reg)
    // PCPlus4D: PCPlus4F_reg (aligned)
    // ------------------------------------------------------------------
    assign InstrD   = (rst == 1'b0) ? 32'h00000000 : InstrF_reg;   // BRAM reg → ID stage
    assign PCD      = (rst == 1'b0) ? 32'h00000000 : PCF_reg;
    assign PCPlus4D = (rst == 1'b0) ? 32'h00000000 : PCPlus4F_reg;

endmodule
