import struct

def encode_i(opcode, funct3, rd, rs1, imm12):
    imm12 = imm12 & 0xFFF
    inst = (imm12 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode
    return f"{inst:08X}"

def encode_s(opcode, funct3, rs1, rs2, imm12):
    imm12 = imm12 & 0xFFF
    imm_11_5 = (imm12 >> 5) & 0x7F
    imm_4_0 = imm12 & 0x1F
    inst = (imm_11_5 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (imm_4_0 << 7) | opcode
    return f"{inst:08X}"

# Only using addi
def addi(rd, rs1, imm12):
    return encode_i(0x13, 0, rd, rs1, imm12)

def sw(rs1, rs2, offset):
    return encode_s(0x23, 2, rs1, rs2, offset)

def lw(rd, rs1, offset):
    return encode_i(0x03, 2, rd, rs1, offset)

def nop():
    return addi(0, 0, 0)

insts = []

# Construct `x1` = 0x1000 = 4096. 4096/2 = 2048. 2047 + 2047 + 2 = 4096.
# addi x1, x0, 2047
insts.append(addi(1, 0, 2047))
# addi x1, x1, 2047
insts.append(addi(1, 1, 2047))
# addi x1, x1, 2
insts.append(addi(1, 1, 2))

# x4 = 1
insts.append(addi(4, 0, 1))
# x0 is always 0 in RISC-V, but we might need to be sure if Register_File ensures it. Register_File.v: `assign RD1 = (A1 == 0) ? 0 : Registers[A1];` Yes.

# To load A and B, we can just use the values from Data_Memory since it's already pre-loaded!
# Data_Memory has:
# mem[1] = 0x00070401 (Row 1 of A)
# mem[2] = 0x00030201 (Col 1 of B)
# So we can just LOAD those values into x2 and x3 !
# Wait, data memory base is 0.
# word address 1 => byte address 4.
# So `lw x2, 4(x0)`
insts.append(lw(2, 0, 4))
insts.append(nop())
insts.append(nop())
# `lw x3, 8(x0)`
insts.append(lw(3, 0, 8))
insts.append(nop())
insts.append(nop())

# Now store to MMIO
# MMIO base is x1 = 0x1000.
# sw x2, 4(x1)  -> a_rows_flat
insts.append(sw(1, 2, 4))
# sw x3, 8(x1)  -> b_cols_flat
insts.append(sw(1, 3, 8))

# Enable systolic array: sw x4, 0(x1) -> global_en = 1
insts.append(sw(1, 4, 0))
# Disable: sw x0, 0(x1) -> global_en = 0
insts.append(sw(1, 0, 0))

# Wait 15 cycles
for _ in range(15):
    insts.append(nop())

# Load output from PE00 (word offset +0 from outputs -> 0x1000 + 12 = 0x100C)
insts.append(lw(10, 1, 12))

# Pad with NOPs so simulation does not fetch uninitialized instruction memory ('x')
for _ in range(5):
    insts.append(nop())

with open("memfile.hex", "w") as f:
    f.write("@00000000\n")
    for i in insts:
        f.write(i + "\n")
