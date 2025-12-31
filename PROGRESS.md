# Progress on my Zig Operating System: Day 0

## Purpose

This project is primarily for learning more about systems programming and the **Zig programming language** by gradually building a **kernel / operating system** entirely in Zig!

My approach is to digest the Zig language reference as well as systems concepts **piece by piece**, through writing explanations for concepts when I genuinely need deeper clarity in order to help me learn. What I usually do is delete these comments in code, or just rewrite a `README.md` file, but my goal here is to actually detail my thought process (no matter how bizarre) by intentionally **not** deleting things as I'm going through this `PROGRESS.md` file. In doing this, I think it will speed up my learning progress by immersing myself in things that I "have" to do. This is how I learned Arch Linux, C++, and neovim all at once, by full immersion. If I work on this project and get it to the point where I can daily drive it, maybe it will also make me a better developer! Since this isn't intended for the masses, I'll continue to iterate only for things that I feel that I need to continue doing development, and this should never replace my personal desktop computer. I'll be assuming no batteries included, which means I'll be “reinventing the wheel” where it helps me understand what’s happening at the machine/OS level.

Any Zig-specific language notes live in `ZIGREF.md`.

Any current TODO tasks are in a `TODO.md` file.

---

## Project goals for the hobby OS

- **Written entirely in Zig**
- **No C standard library**
- The OS should eventually be able to:
  - Boot reliably on target hardware (initially in an emulator)
  - Provide basic I/O:
    - keyboard, mouse, display
  - Provide a basic user environment:
    - text-mode UI first, then more as needed
    - a basic text editor
  - Provide basic networking:
    - simple protocols first, then higher-level functionality
  - (Stretch goal) audio input/output:
    - microphone input and speaker output (expected to be the hardest milestone)

Long-term ambition: have enough of a userland + runtime environment that development on the OS is feasible (eventually making it possible to use **Zig tooling / Zig stdlib-like conveniences** inside the OS).

---

## Current status

**Date:** December 29, 2025  
**Experience:** ~1.5 years hobby programming, ~6 months professional

I’m doing this primarily for the learning challenge and enjoyment.

---

## Target architecture + OS style

- **Architecture:** RISC-V (likely 32-bit initially via QEMU, then real hardware later via a 64-bit implementation)
- **Kernel style inspiration:** Minix-style modularity (microkernel-ish / modular design) since modular designs are easier to study and evolve than monolithic designs when learning.

---

## Inspiration / starting point

Early bootstrapping and structure will take inspiration from:

- https://operating-system-in-1000-lines.vercel.app/en/

(Goal: use it as a guide initially, then do my own thing.

---

## Development environment dependencies

These are tools needed to build, inspect, and run early versions of the OS. Some of these may later be replaced or reimplemented purely as a learning exercise, but the priority is first and foremost the OS.

### Shell / basic utilities

- `bash` (or equivalent shell)
  - I’m currently using `nushell` on my Arch Linux installation
  - Eventually, the OS will need its own shell or command environment
- `tar`
  - Used for packaging / bundling assets during early development
  - Might later be replaced with a minimal custom format/tooling if useful

### Toolchain / binary inspection

The structure below is first the `c` option then the `zig` option as `c` & `zig`

- `clang` & `zig cc`
  - `clang` is not strictly required since I'll be using Zig for everything, but potentially useful for comparison/testing
- `lld` & `zig ld.lld` (linker)
  - Needed for linking object files into ELF binaries (Zig can drive linking, but the underlying linker may still matter)
- `llvm-objcopy` & `zig objcopy`
  - Convert and manipulate object/binary formats
- `llvm-objdump` & `TBD - object dumping soon, to a computer near you`
  - Disassembler (very useful for verifying codegen and debugging)
- `llvm-readelf` & `TBD 2: Revenge of the illiterate Elf`
  - Inspect ELF headers/sections (useful for loader/kernel bring-up)

> Note: Zig often bundles or interfaces with LLVM tooling, so I can see if the `llvm-*` can be replaced with Zig. For early learning, having the LLVM utilities available will be extremely useful.

### Emulation before eventual hardware

- `qemu-system-riscv32`
  - 32-bit RISC-V CPU/system emulator
  - Essential for rapid iteration early on
  - Eventually replaced by testing on a real RISC-V board

---

### Git

I'll be using `git` for version control. Below is a starting .gitignore file that I'll be using for the project

### `.gitignore`

```gitignore
/disk/*
!/disk/.gitkeep
*.map
*.tar
*.o
*.elf
*.bin
*.log
*.pcap

zig-out/
.zig-cache/
```

---

# Day 1, Part 1: Creating the project and research

Summary overview of the day

- I ran `zig init`, `git init`, and made a `.gitignore` file.
- I've also learned a couple of things about RISC-V from the Volume I -- Unprivileged ISA and Volume II -- Privileged ISA

The goal here was to do some project scaffolding and to read through enough of the RISC-V manual/documentation to not be lost when I'm reading/writing implementation code.

## RISC-V Volume I -- Unprivileged ISA (what is it and what I'm reading for now)

This seems to be the "normal instruction set" and execution mode and forms the basic underlying knowledge for the ISA. Chapters 1-4 cover the **Base Integer Instruction Set** for 32 and 64 bit architectures, while chapters 5-32 are extensions. This is called the **unprivileged** ISA because these instructions are generally usable at any privilege level (U/S/M), and don't by themselves define OS control mechanisms like trap vectors, privilege transitions, or page tables.

What I'm keeping right now (for Boot -> UART print):

- RV32I basics: registers, instruction formats (enough to read disassembly), control flow (`jal`, `jalr`, branches), loads/stores.
- The definition of "trap / exception / interrupt" at a conceptual level (even though the actual trap machinery is in the privileged Vol 2 spec).

Some useful extensions will be **Zicsr** (Chapter 6), and **Zifencei** (Chapter 5), so at the very least I should probably read Chapters 1-6 (so far I've mostly skimmed through these chapters)..

## RISC-V Volume II -- Privileged ISA

This is more of the OS side of things if I'm understanding correctly. It covers what I need to know for running the operating systems and dealing with supervisor/machine mode behavior?

My current working mental model is:

- Volume 1 tells me what instructions mean in general (the baseline machine language).
- Volume 2 tells me how privilege levels work and how an OS controls the machine: trap vectors, CSR's, privilege transitions, interrupts, and virtual memory (MMU/paging).

## Some low level basics for RISC-V

Let's dive into some low level concepts, this is a first for me as well.

### Assembly basics

Take the below assembly code:

```asm
# opcode operand, operand, operand
addi a0, a1, 123
```

The assembly code contains an opcode, which is the instruction name `addi`. The `a0, a1, 123` are the operands to the instruction `addi`. You can read this as, "`addi` adds `123` to register `a1`, and store the result in `a0`."

### Register basics

Registers are temporary variables in the CPU, and they are way faster than memory because a CPU reads data from memory into registers, does arithmetic operations on registers, and writes the results back to memory/registers... What does this mean? Are registers directly on the CPU? I think so. This would make sense why they are much more efficient to use. From the official RISC-V Volume 1 documentation, Chapter 2.2 Programmer's Model for Base Integer ISA, it seems like there are 32 registers for the RV32I, which are each 32 bits wide, i.e. `XLEN=32`., where register `x0` is hardwired to be all 0, and `x1` -> `x31` are general purpose registers that hold values of various instructions interpreted as a collection of boolean values, or as 2's complement signed binary integers or unsigned binary integers. Then there is 1 additional unprivileged register: the program counter `pc`, which holds the address of the current instruction (is this where the foundation of a pointer comes from?)

- `x0/zero` Defines the zero register, or the register that contains 0. Basically hard wired to be 0.
- `x1` -> `x31` Are your general purpose registers.
- `pc` Program counter, which holds the address of the current instruction.

Although there are no "special" registers in the hardware itself, there are ABI conventionss that we must adhere to. These are taken from the riscv-asm-manual located here: https://github.com/riscv-non-isa/riscv-asm-manual/blob/main/src/asm-manual.adoc

- `x0` as `zero` and is still hardwired to be all 0's.
    - Reading this returns 0 and writes to it are ignored.

- `x1` as return address `ra`, which is used as the return address for jumps.

- `x2` as stack pointer `sp`.

- `x3` as global pointer `gp`.

- `x4` as thread pointer `tp`.

- `x5` -> `x7` as temporary registers `t0` -> `t2`.
- `x28` -> `x31` as temporary registers `t3` -> `t6`.

- `x8` as a saved register 0 or frame pointer `s0` or `fp`.
- `x9` as the saved register `s1`.
- `x18` -> `x27` as saved registers `s2` -> `s11`.

- `x10` & `x11` as return value or function argument 0 & 1 `a0` & `a1`.
- `x12` -> `x17` as function arguments `a2` -> `a7`.

- `pc` as the program counter `pc`.
    - This is separate from the base registers in contrast to other processors such as ARM-32.

- NOTE: An important distinction for the above registers:
    - The saved registers `s0` -> `s11` should survive function calls (callee-saved).
    - The argument registers `a0` -> `a7` and the temporary registers `t0` -> `t6` do **NOT** survive calls (caller-saved).
    - This most likely matters immediately for boot stubs that call into other code, trap handlers (save/restore needs to be correct, and reading compiler-generated assembly, which hopefully I may be able to manipulate with zig to make sure there are no optimizations made?).

Also, the Floating Point registers are named `f0` -> `f31` and are accessed through the F extension, the D extension widens the 32 registers to 64 bits, and the Q extension widens the 32 registers to 128 bits.

### Memory Access

Most data is fast in registers, but since there are so few of them, we need memory. We can read/write data from/to memory using the `lw` and `sw` instructions (load word and store word, respectively).

```asm
lw a0, (a1) # Read a word (32-bits) from address in a1
            # and store it in a0. In C, this would be: a0 = *a1;
sw a0, (a1) # Store a word in a0 to the address in a1.
            # In C, this would be: *a1 = a0;
```

As we can see, we can consider `(...)` as a pointer dereference in C language. In this case, `a1` is a pointer to a 32-bits-wide value (a word).

- As an aside, offsets exist as well, so most real code will be `lw a0, 12(sp)` or `sw ra, 28(sp)` -- the `(reg)` form is the zero offset case.
- Memory mapped I/O is still loads/stores, so devices are controlled by reading/writing specific memory addresses (so load/store basics are directly relevant to UART).

### Branch Instructions

Branch instructions change the control flow of the program and are used to implement `if`, `for`, and `while` statements.

```asm
    bnez a0, <label> # To to <label> if a0 is not zero
    # If a0 is zero, continue here

<label>:
    # If a0 is not zero, continue here
```

`bnez` stands for "branch if not equal to zero" or more succinctly "branch not equal zero". Other common branch instructions includes `beq` (branch if equal), and `blt` (bacon lettuce tomato.. err I mean, branch if less than). They are similar to `goto` in C, but with conditions. It's good to remember that branches are PC-relative and have a limited range. Long distance jumps are usually done with `jal`/`jalr` sequences (or assembler "far branch" expansions).

### Function Calls

`jal` (jump and link) and `ret` (return) instructions are used for calling functions and returning from them:

- `jal` jumps to a label and stores the return address in `ra` (x1) if you tell it to.
- `ret` is a pseudoinstruction that returns the address in `ra` (it expands to a `jalr`).

```asm
    # Call: int func(int a) { returns a + 1; }
    li a0, 123 # Loads 123 into a0 register (arg0)
    jal ra, func # Call func; saves return address in ra

    # After the function call, continues here...
    # Return value is now in a0

func:
    addi a0, a0, 1 # a0 = a0 + 1
    ret            # return to ra (== jalr x0, 0(ra))
```

Useful to know, `jal x0, label` is just an unconditional jump (no return address saved), while `jalr` is an indirect jump (jump to address in a register immediately), and this is how returns work, and also how calling function pointers work.

### Stack Basics

The stack is a LIFO memory space used for function calls and local variables. It grows downwards, and the stack pointer `sp` points to the top of the stack. 

```asm
    addi sp, sp, -4 # allocate 4 bytes
    sw a0, 0(sp) # store a0 to stack (push)

    lw a0, 0(sp) # load a0 from stack (pop)
    addi sp, sp, 4 # deallocate 4 bytes
```

### CPU modes (privilege levels)

RISC-V has multiple privilege modes, each with different permissions:

- **M-mode (Machine mode)**: highest privilege. Firmware / "BIOS-like" layer often runs here (e.g. OpenSBI on many setups)
- **S-mode (Supervisor mode)**: where the kernel typically runs ("kernel mode")
- **U-mode (User mode)**: where applications run.

For QEMU development, there are 2 common situations:

- Some registers/instructions are only legal in higher privilege modes.
- Traps (exceptions/interrupts) change control flow and may change privilege level.

### Privilege instructions and CSRs (what I care about now)

"Privilege instructions" are operations that normal applications aren't allowed to execute in U-mode. These are the tools the kernel/firmware use to control the machine.

The ones that keep showing up early in OS work are:

- CSR read/write instructions
    - `csrr*` / `csrw*` / `csrs*` / `csrc*`
    - Used to configure interrupts, trap vectors, paging, etc.
- Return-from-trap instructions
    - `sret` (return from supervisor trap)
    - `mret` (return from machine trap)
- TLB / Paging maintenance
    `sfence.vma` (flush address translation / TLB after page table changes)
- Wait-for-interrupt
    `wfi` (park the CPU until the cops, I mean until an interrupt arrives; useful for idle loops later)

CSRs stand for "Control and Status Registers" -- basically the CPU's configuration/state "knobs" and "statuus readouts". Some supervisor-level CSRs that I expect to touch later:
- `stvec` (trap vector base)
- `sepc` (saved PC on trap)
- `scause` / `stval` (trap reason / extra info)
- `sstatus` / `sie` / sip (interrupt enable/status)
- `satp` (paging enable + page table root)

### Zig inline assembly

I'll need to know how to write zig inline assembly. Details are taken from a mixture of places but I've learned most of it from the zig reference documentation on inline assembly in zig found here: https://ziglang.org/documentation/master/#Assembly

Typical OS/kernel cases will be:

- Reading/writing CSRs (e.g. `sstatus`, `stvec`, `sie`, `satp`)
- Executing privileged instructions (e.g. `sfence.vma`, `sret`, `wfi`)
- Tiny "machine barriers" where the compiler must not reorder memory
- Very early boot code where I need deterministic register behavior.

For those cases, Zig supports inline assembly via an `asm` expression.

Inline assembly is an expression, and optionally uses `volatile`. However, we will need this because:

- `volatile` means: "this has side effects, so don't optimize it away even if the output is unused."
- Without `volatile`, Zig is allowed to delete it if the result is unused.

```zig
asm volatile (
    // assembly goes here
    : [out] "<constraint>" (-> OutType)
    : [in] "<constraint>" (in_value)
    : .{ /* clobbers */ }
);
```

**Register placeholders**: inside the assembly string, you can write `%[name]` to refer to an operand by name.
A literal `%` is written as `%%`.

**Constraints**: these follow LLVM/GCC “extended asm” rules and are considered unstable in Zig (meaning the exact semantics/ergonomics may change in the future). For now, I’ll stick to simple, portable constraints like:

`"=r"` for an output in a general-purpose register
`"r"` for an input in a general-purpose register

Clobbers: I must declare any registers (and/or `"memory"`) that the asm can destroy.
Failing to declare the full clobber set is unchecked illegal behavior (silent miscompiles are possible).

Read a CSR example `sstatus`:
```zig
pub inline fn read_sstatus() usize {
    return asm volatile ("csrr %[out], sstatus"
        : [out] "=r" (-> usize),
        :
        : .{});
}
```

Write a CSR example `stvec`:
```zig
pub inline fn write_stvec(addr: usize) void {
    asm volatile ("csrw stvec, %[in]"
        :
        : [in] "r" (addr),
        : .{ .memory = true });
}
```

TLB / page-table fence example `sfence.vma`:
```zig
pub inline fn sfence_vma() void {
    asm volatile ("sfence.vma"
        :
        :
        : .{ .memory = true });
}
```

Wait for interrupt example `wfi`:
```zig
pub inline fn wfi() void {
    asm volatile ("wfi"
        :
        :
        : .{});
}
```

## Moving past the 1k LoC OS challenge

We will start with this as a starting point, but will need to implement things that are not implemented in the article/book(?), like timer interrupts (for timeouts + optional preemption), external interrupts, and potentially IPC (if we split drivers/filesystems into userland servers).

# Day 1, Part 2: Booting the Kernel

## Let's start by booting OpenSBI

```sh
touch run.sh
chmod +x run.sh
```

Then let's get this content inside run.sh

```sh
#!/bin/bash
set -xue

# QEMU file path
QEMU=qemu-system-riscv32

# Start QEMU
$QEMU -machine virt -bios default -nographic -serial mon:stdio --no-reboot
```

Here's what each of these options mean:

- `-machine virt`: Start a virtual machine.
- `-bios default`: Use the default firmware (OpenSBI is the default for QEMU)
- `-nographic`: Start QEMU without a GUI window
- `-serial mon:stdio`: Connect QEMU's standard i/o to the virtual machine's serial port. Specifying `mon:` allows switching to the QEMU monitor by pressing `Ctrl+A` then `C`.
- `--no-reboot`: if the virtual machine crashes, stop the emulator without rebooting (useful for debugging)

Running the above script runs the program. To exit type `Ctrl+A` then `C`, then type `q`+`<Enter>`

Some commands in the virtual environment includes:

- C-a h    print this help
- C-a x    exit emulator
- C-a s    save disk data back to file (if -snapshot)
- C-a t    toggle console timestamps
- C-a b    send break (magic sysrq)
- C-a c    switch between console and monitor
- C-a C-a  sends C-a

### Linker script

A linker script is a file which defines the memory layout of the executable file. Based on the layout, the linker assigns memory addresses to functions and variables.

```sh
touch kernel.ld
```

Then add this content to the `kernel.ld` file:
```ld
ENTRY(boot)

SECTIONS {
    . = 0x8020000;

    .text :{
        KEEP(*(.text.boot));
        *(.text .text.*);
    }

    .rodata : ALIGN(4) {
        *(.rodata .rodata.*);
    }

    .data : ALIGN(4) {
        *(.data .data.*);
    }

    .bss : ALIGN(4) {
        __bss = .;
        *(.bss .bss.* .sbss .sbss.*);
        __bss_end = .;
    }

    . = ALIGN(4);
    . += 128 * 1024; /* 128KB */
    __stack_top = .;
}
```

- The entry to the linker script is the `boot` function.
- The base address is `0x80200000`
- The `.text.boot` section is always placed at the beginning.
- Each section is placed in the order of `.text`, `.rodata`, `.data`, and `.bss`.
- The kernel stack comes after the `.bss` section, and its size is 128KB.

Section meanings

- `.text`: This contains the code of the program
- `.rodata`: This contains constant read-only data
- `.data`: This contains read/write data
- `.bss` This contains read/write data with an initial value of 0.

The first part is the `ENTRY(boot)` which declares that the `boot` function is the "entry" point of the program. Then the placement of each section is defined within the `SECTIONS` block.

The `*(.text .text.*)` directive places the `.text` section and any sections starting with `.text` from all files (`*`) at that location. The `.` symbol represents the current address. It automatically increments as data is placed, such as with `*(.text)`. The statement `. += 128 * 1024` means "advance the current address by 128KB". The `ALIGN(4)` directive ensures that the current address is adjusted to a 4-byte boundary.

Finally, `__bss = .` assigns the current address to the symbol `__bss`. In C language, you can refer to a defined symbol using `extern char symbol_name`.

### Minimal kernel

We're now ready to start writing the kernel. Let's start by creating a minimal one in zig.


