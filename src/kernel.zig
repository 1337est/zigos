const StackTrace = @import("std").builtin.StackTrace;

// Linker-provided symbols from kernel.ld
extern var __bss: u8;
extern var __bss_end: u8;
extern var __stack_top: u8;

// Equivalent to: void *memset(void *buf, char c, size_t n)
pub fn memset(buf: [*]u8, c: u8, n: usize) [*]u8 {
    var p: [*]u8 = buf;
    var i: usize = 0;
    while (i < n) : (i += 1) {
        p[i] = c;
    }
    return buf;
}

// Equivalent to: void kernel_main(void) { memset(__bss,0,__bss_end-__bss); for(;;); }
pub export fn kernel_main() noreturn {
    const bss_start = @intFromPtr(&__bss);
    const bss_end = @intFromPtr(&__bss_end);

    const len: usize = bss_end - bss_start;
    _ = memset(@ptrFromInt(bss_start), 0, len);

    while (true) {
        asm volatile ("wfi");
    }
}

// Minimal panic handler (required in freestanding environments).
pub fn panic(msg: []const u8, trace: ?*StackTrace, ret_addr: ?usize) noreturn {
    _ = msg;
    _ = trace;
    _ = ret_addr;
    while (true) asm volatile ("wfi");
}

// Boot stub: put it in .text.boot so your linker script KEEP(*(.text.boot)) grabs it.
// This matches your C:
//   mv sp, __stack_top
//   j kernel_main
comptime {
    asm (
        \\.section .text.boot, "ax"
        \\.globl boot
        \\.type boot, @function
        \\boot:
        \\  la sp, __stack_top
        \\  j  kernel_main
    );
}
