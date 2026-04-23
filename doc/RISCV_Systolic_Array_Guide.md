# RISC-V Systolic Array Coprocessor Guide

Welcome to the RISC-V 32I 5-Stage Pipelined Processor integrated with a custom 3x3 Systolic Array! This document serves as a comprehensive guide for configuring inputs, writing compatible tests, simulating, and visualizing the results.

---

## 1. Architectural Overview

### The RISC-V Pipeline
The core is a standard 32-bit RISC-V (RV32I) 5-stage pipeline:
1. **Fetch (IF)**: Reads instructions from `Instruction_Memory`.
2. **Decode (ID)**: Decodes the instruction and fetches from `Register_File`.
3. **Execute (EX)**: Includes the ALU for mathematical operations and address computation.
4. **Memory (MEM)**: Includes both Data RAM (`Data_Memory.v`) and Coprocessor MMIO (`Systolic_MMIO.v`).
5. **Writeback (WB)**: Writes arithmetic or memory results back into registers.

### Systolic Array Coprocessor
The coprocessor is a **3x3 matrix multiplication array** implemented in `Controller.v` and `pe.v`. Data flows pipelined across the array mathematically multiplying horizontal Rows of A against vertical Columns of B. 

### MMIO Integration
Instead of creating custom RISC-V Assembly instructions to control the systolic array, it operates via **Memory-Mapped I/O (MMIO)**. This allows the processor to inject data into and pull data out of the systolic array natively using standard `sw` (Store Word) and `lw` (Load Word) instructions pointed at a designated memory address.

The memory address boundary is mapped at byte address `0x1000` (which is word address `1024`):
- `0x1000` -> **global_en** (Write `1` to begin clocking the systolic array, `0` to stop).
- `0x1004` -> **a_rows_flat** (Write Matrix A input row).
- `0x1008` -> **b_cols_flat** (Write Matrix B input col).
- `0x100C` through `0x102C` -> **psums_flat** (Read-Only results from PEs 00 to 22).

---

## 2. Processor Limitations & Writing Assembly

To guarantee safe and predictable operation, keep the following hardware constraints in mind when writing test software:

> [!WARNING]
> **No `LUI` Support**: The current implementation of `Main_Decoder.v` does not support the `lui` (Load Upper Immediate) opcode (`0x37`). You cannot load a 32-bit memory address natively in two instructions via Python `li()`. 
> *Workaround*: Synthesize the `0x1000` MMIO base address dynamically inside registers using sequential `addi` instructions.

> [!WARNING]
> **No Load-Use Pipeline Stall**: The `Hazard_unit.v` only supports simple data-forwarding. It does **not** dynamically stall the pipeline when an instruction attempts to consume a value from an immediately preceding `lw` instruction.
> *Workaround*: Always manually insert two `nop()` instructions immediately following any `lw` instruction before attempting to use the loaded register.

You can modify and generate your assembly test scripts easily using the python helper `test_asm.py`.

```python
# test_asm.py snippet
# Safely build Address 0x1000 without using the unsupported `lui`
insts.append(addi(1, 0, 2047))
insts.append(addi(1, 1, 2047))
insts.append(addi(1, 1, 2))  # x1 = 4096 (0x1000)

# Load safely with padded NOPs
insts.append(lw(2, 0, 4))
insts.append(nop()) 
insts.append(nop())
```

Generate the instructions using Python:
```bash
py test_asm.py
# outputs machine hex to memfile.hex
```

---

## 3. Changing the Input Matrices

Because standard constants take a lot of code to establish without `LUI`, the fastest method to provide matrices A and B is to statically initialize them directly inside of `Data_Memory.v` and load them into registers.

Open `Data_Memory.v` and modify the values in the `initial` block:
```verilog
    initial begin
        mem[0] = 32'h00000000;
        mem[1] = 32'h00070401; // Row 0 of Matrix A (1, 4, 7)
        mem[2] = 32'h00030201; // Column 0 of Matrix B (1, 2, 3)
        // Add more rows/cols sequentially here...
    end
```

Inside your `test_asm.py`, these values can be efficiently loaded into registers using basic `lw` commands. 
*Note: The hardware Data Memory is mapped to `0x0000`, so loading `mem[1]` translates to byte address `4`.*
```python
insts.append(lw(2, 0, 4)) # Reaps 0x00070401 into reg x2
insts.append(nop())
insts.append(nop())

# Inject into MMIO (Base Address 0x1000 already saved in x1)
insts.append(sw(1, 2, 4)) # mmio.a_rows_flat <= x2
```

---

## 4. Compilation & Verification

The processor runs fully within **Icarus Verilog**. The core logic is instantiated sequentially by `Pipeline_Top.v` and dynamically monitored over 10,000pS intervals by `pipeline_tb.v`.

Ensure you are located in the `src` directory containing your `.v` files before compiling:

> **Compilation Workflow**
> 1. Generate Hex Instructions: `py test_asm.py`
> 2. Compile the Verilog: `iverilog -o out.vvp pipeline_tb.v Pipeline_Top.v`
> 3. Run Simulation Binary: `vvp out.vvp`

The output of the `vvp` simulation provides cycle accurate `$monitor` readouts letting you trace the exact progression of Instructions, ALU calculations, and Writeback operations on each clock beat.

---

## 5. Visualizing the Waveforms

When `vvp out.vvp` is executed, the testbench dynamically generates a `dump.vcd` visual trace. 

To easily visualize how data transitions through the pipeline, penetrates the MMIO interface, cascades between your Processing Elements, and populates `psum`, I have generated a custom GTKWave save template for you.

To open GTKWave with this customized view, launch:
```bash
gtkwave dump.vcd systolic_pipeline.gtkw
```

### Navigating `systolic_pipeline.gtkw`
- **Global Inputs**: Base `clk` and `rst` traces.
- **Pipeline Signals**: Core RV32I execution variables like `InstrD`, `ALU_ResultM`, and `ResultW` allowing you to pinpoint where an instruction is processing.
- **Systolic Array Global**: Data entering the Matrix via `a_rows_flat` and `b_cols_flat`.
- **Individual PE Sums**: Expanding mathematical `psum` outputs separated accurately by arrays `(PE00->PE22)`, showcasing data accumulation cycle-by-cycle.

---
You are now ready to engineer custom Matrix algorithms inside this hardware accelerator!
