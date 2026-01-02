Learning resources includes:

# Operating System in 1,000 Lines - https://operating-system-in-1000-lines.vercel.app/en/

# The RISC-V Instruction Set Manual - https://github.com/riscv/riscv-isa-manual/tree/main
## Volume I: RISC-V Unprivileged ISA Architecture - https://docs.riscv.org/reference/isa/unpriv/unpriv-index.html
## Volume II: RISC-V Privileged ISA Architecture - https://docs.riscv.org/reference/isa/priv/priv-index.html

# RISC-V-ASM Manual - https://github.com/riscv-non-isa/riscv-asm-manual/tree/main

# RISC-V Assembly Code, Privilege, Virtual Memory, Encoding, Verilog - https://youtube.com/playlist?list=PLbtzT1TYeoMiKup6aoQc3V_d7OvOKc3P5&si=0LfmI4Hy2f24y3tZ

## Registers

- RISC-V has 32 general purpose registers
- Register sizes:
    - RV32 has 32 bit registers
    - RV64 has 64 bit registers
    - RV128 has 128 bit registers
- None of the registers (minus a few) have special meaning and can be used for anything, but there are programming conventions that we should try and adhere to.
- There's a single program counter (PC)
    - Gives the address of the instructions being executed
    - Is not a general purpose register, and in RV32 -> 32 bits, and in RV64 -> 64 bits, RV128 -> 128 bits. However, it could be smaller (in specifically the RV64/RV128 implementation, dependent on maximum memory size).
- There's also a number of control and status registers (CSRs)
    - Used to control the operation of the processor core

### Register Names

- General purpose register names are x0, x1, ..., x31
    - x0    zero,   hardwired to be all 0's across its register bits
        - When used as a **source** register, when you want the value 0.
        - When used as a **destination** register, discards the result.
    - x1    ra,     return address, used for CALL and RET instructions
        - CALL Instruction does not push the return address onto an in memory stack, but instead saves the return address in the ra/x1 register.
        - RET instruction, instead of going to memory, can jump to the address that was saved in the ra/x1 register.
    - x2    sp,     stack pointer and points to the top of the stack.
    - x3    gp,     global pointer points to an area where global/static variables are kept. 
    - x4    tp,     thread pointer points to an area where variables are kept. Used to make addressing easier per thread because it is thread specific? Can somehow include the thread identifier, parameters to the thread, or static/global variables local to the thread.
    - x5    t0,     temporary registers t0 -> t6. These are used as "Work" registers... work meaning they do work? Use them as you need them probably. It seems that they can be modified by any function that's called. So if you're using them within some function, you need to be careful that your register it's overwritten by a separate function using that temporary register (in case you needed the value). This means that these temporary registers are "Caller Saved", meaning if you want them to have values that are preserved across function calls, then it's the responsibility of the caller function to save the values somewhere, presumably on a stack/memory.
    - x6    t1,
    - x7    t2,
    - x8    s0,     saved registers s0 -> s11. These are similar to the temporary registers in that they can be used as general work registers for whatever computation your function has to do, but unlike the temporary registers, these are said to be "Callee saved", meaning if used in a function, that function must save the previous register values, and before returning needs to restore that old value. Therefore if you need something that is going to be reserved across a function call, an s register is a good choice because it will first save the previous value, then restore that value before it returns. This means you can rely on any called functions not modifying the s registers.
    - x9    s1,
    - x10   a0,     argument registers a0 -> a7. In order to pass arguments into functions, there are by convention 8 registers that are dedicated to arguments. When we have a function that has 8 or fewer arguments, we can pass those directly into these registers. If there are more than 8 or larger than the register size? Then we must pass them onto the stack. If the function returns a result, then by convention the result is returned in a0. These are also "Caller Saved" registers, meaning the caller needs to save these. If you have 2 functions, each with 5 arguments, then there are 2 extra arguments that will likely be overwritten. Therefore it's the caller's duty to save them somewhere.
    - ...
    - x17   a7,
    - x18   s2,     more saved regs
    - ...
    - x27   s11,
    - x28   t3,     more temporaries
    - x29   t4,
    - x30   t5,
    - x31   t6,


## Terminology

- A byte is:         8 bits, 1 byte
    - Hex Example: 0x12
    - signed size: -128 ... +127
    - unsigned size: 0 ... +255
- A halfword is:    16 bits, 2 byte
    - Hex Example: 0x1234
    - signed size: -32,768 ... +32,767
    - unsigned size: 0 ... +65,535
- A word is:        32 bits, 4 byte
    - Hex Example: 0x1234abc
    - signed size: -2,147,483,648 ... +2,147,483,647
    - unsigned size: 0 ... +4,2944,967,295
- A doubleword is:  64 bits, 8 byte
    - Hex Example: 0x1234567890abcdef,   
    - signed size: -10^18 ... +10^18 (approx)
    - unsigned size: A bit number, err I mean big number

## Instruction Sets

- Full-Sized Instruction Set is mandatory. Every instruction is a word in size (32 bits/4 bytes) and is always included regardless of RV32, RV64, or RV128.
- Compressed Instruction Set is optional and not necessary. You know when you're dealing with compressed instructions because they'll have assembly notion like `c.*`, e.g. `c.add`. Also they will only be a halfword in size (16 bits/2 bytes). Also, not all full-sized instruction have a compressed counterpart. Reasons to potentially have these is that it reduces code size for potential increases in execution speed.

- Example instruction:          `myLabel:  add      x20, x6, x7      # Adds contents of regs x6 and x7, and stores them in x20`
- Example instruction syntax:   `[label:] [opcode   [operands]]     [# comments] \n`

### Instruction set opcodes

The below `myLoop` example is used in other sections as well.

- `myLoop:  add     t0, a0, a1  # adds the first 2 args regs and stores them in first temp reg`

Some opcode examples are:
- `add` machine instruction
- `call` pseudo instruction
- `c.add` compressed instruction
- `.word` assembler directive

### Instruction set labels

For the `myLoop` example above, the label can contain alphanumeric, and underscores. The label is a symbolic name for the value of the address of the next thing that occurs. In the `myLoop` example, the next thing is the `add` instruction, so the `myLoop` is a symbolic name for the address of the `add` instruction? I don't get it I think... This means if it's on the same line as an assembler directive (.byte, .word, ...), then it's the address of the data item. Also, if it's on it's own line (it's the only thing on that line), then it's the address of the next instruction, data.

### Instruction set operands

Operands are separated by commas and come after the instruction. They also have 2 forms they come in: Registers, and Immediate values.

- Register form operands:   `myLoop: add    t0, a0, a1  # adds the first 2 arg regs
- Immediate Value form:     `myLoop: addi   t0, a0, 4   # adds 4 to the first arg reg

Immediate values can have the forms:

- Decimal:      `123`
- Hex:          `0x12ab`
- Symbolic:     `mySymb`
- Expression:   `0x100 * (3 + mySymb)`

Usually the order of operands is `rd, rs1, rs2`, where `rd,` is the destination register, and `rs1, rs2` are the source registers. That's why I've been saying that the `add` instruction put's the value into the first operand after the instruction. The notation for these operands is below:

rd                  Destination Reg
rs1, rs2            Source Regs
imm, imm12, off     Immediate values
address             Any address

For the example of storing instructions, the destination is actually listed last:

`sw     rs2, off(rs1)   # store rs2 into memory at the destination offset specified at register rs1` 

# Github Repos for Reference

https://github.com/zig-osdev/riscv-barebones

https://github.com/ZeeBoppityZagZiggity/ZBZZ.OS

