// =============================================================================
// Memory_Cycle.v  –  MEM stage with BRAM / MMIO read-latency handling
//
// BRAM / MMIO READ TIMING:
//   The address (ALU_ResultM) is presented to Data_Memory and Systolic_MMIO
//   at the START of the MEM stage (rising edge of clk when instr is in MEM).
//   Both BRAM and the registered MMIO present valid ReadData ONE cycle later,
//   i.e. at the START of the WB stage.
//
// CHANGES FROM ORIGINAL:
//   1. ReadDataM_r (the MEM/WB pipeline register for read data) is REMOVED
//      from the clocked always block.  If retained, it would introduce a
//      second register stage: BRAM_output_reg → ReadDataM_r → WB mux,
//      making LW data arrive two cycles late and corrupting write-back.
//
//   2. ReadDataW is now driven directly by ReadDataM (the wire combining
//      BRAM and MMIO outputs).  At the WB-stage clock edge, BRAM/MMIO
//      already present valid data (their internal output register clocked
//      the same edge), so no extra pipeline register is needed here.
//
//   3. All other MEM/WB pipeline registers (RegWrite, ResultSrc, RD,
//      PCPlus4, ALU_Result) are UNCHANGED — they still add one pipeline
//      cycle as before, keeping control signals aligned with the data.
//
//   4. MMIO / DMEM routing is unchanged (is_mmio mux on ALU_ResultM).
//      Word-aligned addressing is handled inside Data_Memory and
//      Systolic_MMIO; Memory_Cycle passes the full ALU result as-is.
//
// Port list: UNCHANGED
// =============================================================================

module memory_cycle(clk, rst, RegWriteM, MemWriteM, ResultSrcM, RD_M, PCPlus4M, WriteDataM,
    ALU_ResultM, RegWriteW, ResultSrcW, RD_W, PCPlus4W, ALU_ResultW, ReadDataW, tx);

    // I/O – identical to original
    input  clk, rst, RegWriteM, MemWriteM, ResultSrcM;
    input  [4:0]  RD_M;
    input  [31:0] PCPlus4M, WriteDataM, ALU_ResultM;

    output        RegWriteW, ResultSrcW;
    output [4:0]  RD_W;
    output [31:0] PCPlus4W, ALU_ResultW, ReadDataW;
    output        tx;

    // ------------------------------------------------------------------
    // MMIO vs DMEM select
    // Addresses >= word 1024 (byte addr 4096) are MMIO.
    // Comparison uses the full ALU result; Data_Memory / Systolic_MMIO
    // extract word address internally via A[31:2].
    // ------------------------------------------------------------------
    wire is_uart          = (ALU_ResultM == 32'd8192);    // UART mapped at 8192
    wire is_mmio          = (ALU_ResultM >= 32'd4096) & ~is_uart; // Systolic MMIO
    wire MemWriteM_dmem   = MemWriteM & ~is_mmio & ~is_uart;
    wire MemWriteM_mmio   = MemWriteM &  is_mmio;
    wire MemWriteM_uart   = MemWriteM &  is_uart;

    wire [31:0] ReadData_dmem;   // BRAM registered output (valid 1 cycle after addr)
    wire [31:0] ReadData_mmio;   // MMIO registered output (valid 1 cycle after addr)

    // ------------------------------------------------------------------
    // Data Memory – synchronous BRAM (1-cycle read latency)
    // ------------------------------------------------------------------
    Data_Memory dmem (
        .clk(clk),
        .rst(rst),
        .WE (MemWriteM_dmem),
        .WD (WriteDataM),
        .A  (ALU_ResultM),
        .RD (ReadData_dmem)      // registered inside Data_Memory
    );

    // ------------------------------------------------------------------
    // Systolic Array MMIO – registered read (1-cycle latency)
    // ------------------------------------------------------------------
    Systolic_MMIO mmio (
        .clk(clk),
        .rst(rst),
        .WE (MemWriteM_mmio),
        .A  (ALU_ResultM),
        .WD (WriteDataM),
        .RD (ReadData_mmio)      // registered inside Systolic_MMIO
    );

    // ------------------------------------------------------------------
    // UART TX MMIO
    // ------------------------------------------------------------------
    wire tx_busy;
    
    uart_tx #(
        .CLK_FREQ(10_000_000), // Assumes 10MHz clock from clock divider
        .BAUD_RATE(9600)
    ) uart_inst (
        .clk(clk),
        .rst(rst),
        .tx_en(MemWriteM_uart),
        .tx_data(WriteDataM[7:0]),
        .tx(tx),
        .tx_busy(tx_busy)
    );

    // Select DMEM or MMIO read result
    // (This must be done in the WB stage using the registered is_mmio_r flag)

    // ------------------------------------------------------------------
    // MEM/WB Pipeline Registers
    //
    // NOTE: ReadDataM_r is intentionally NOT registered here.
    // Data_Memory and Systolic_MMIO already include a 1-cycle output
    // register that aligns ReadData with the WB stage.  Adding another
    // register stage would delay LW data by one extra cycle (total 2)
    // and cause incorrect write-back.
    //
    // All other control/data signals are still registered (1 cycle),
    // matching the pipeline stage boundary exactly.
    // ------------------------------------------------------------------
    reg        RegWriteM_r, ResultSrcM_r, is_mmio_r, is_uart_r, tx_busy_r;
    reg [4:0]  RD_M_r;
    reg [31:0] PCPlus4M_r, ALU_ResultM_r;
    // ReadDataM_r deliberately removed — ReadDataW driven by wire below

    always @(posedge clk or negedge rst) begin
        if (rst == 1'b0) begin
            RegWriteM_r  <= 1'b0;
            ResultSrcM_r <= 1'b0;
            RD_M_r       <= 5'h00;
            PCPlus4M_r   <= 32'h00000000;
            ALU_ResultM_r<= 32'h00000000;
            is_mmio_r    <= 1'b0;
            is_uart_r    <= 1'b0;
            tx_busy_r    <= 1'b0;
        end else begin
            RegWriteM_r  <= RegWriteM;
            ResultSrcM_r <= ResultSrcM;
            RD_M_r       <= RD_M;
            PCPlus4M_r   <= PCPlus4M;
            ALU_ResultM_r<= ALU_ResultM;
            is_mmio_r    <= is_mmio;
            is_uart_r    <= is_uart;
            tx_busy_r    <= tx_busy;
            // ReadData is NOT re-registered here; BRAM/MMIO output register
            // already provides the correct 1-cycle latency alignment.
        end
    end

    // ------------------------------------------------------------------
    // Output assignments
    // ReadDataW is wired directly from the BRAM/MMIO mux output.
    // Its valid data coincides with the WB stage (same cycle that
    // RegWriteW, RD_W, ALU_ResultW become valid), so the Writeback mux
    // selects the correct value with zero additional latency.
    // ------------------------------------------------------------------
    assign RegWriteW  = RegWriteM_r;
    assign ResultSrcW = ResultSrcM_r;
    assign RD_W       = RD_M_r;
    assign PCPlus4W   = PCPlus4M_r;
    assign ALU_ResultW= ALU_ResultM_r;
    assign ReadDataW  = is_uart_r ? {31'b0, tx_busy_r} :
                        is_mmio_r ? ReadData_mmio : 
                        ReadData_dmem;     // Use registered is_mmio and is_uart

endmodule
