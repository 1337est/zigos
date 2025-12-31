const std = @import("std");

pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});

    // Fix target: RV32 freestanding
    const target = b.resolveTargetQuery(.{
        .cpu_arch = .riscv32, // TODO: .riscv64 later
        .os_tag = .freestanding,
        .abi = .none,
    });

    const kernel = b.addExecutable(.{
        .name = "kernel.elf",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/kernel.zig"),
            .target = target,
            .optimize = optimize,
            .strip = false,
        }),
    });

    // kernel style linking
    kernel.entry = .disabled; // We control ENTRY() via kernel.ld
    kernel.linkage = .static;
    kernel.pie = false;

    // Use the linker script
    kernel.linker_script = b.path("kernel.ld");

    // Install to zig-out/bin/kernel.elf
    b.installArtifact(kernel);

    // ------------------------
    // `zig build run` => QEMU
    // ------------------------

    const run_step = b.step("run", "Run the kernel in QEMU (riscv32 virt)");

    const qemu_bin = b.option([]const u8, "qemu", "Path to qemu-system-riscv32") orelse "qemu-system-riscv32";
    const qemu = b.addSystemCommand(&.{
        qemu_bin,
        "-machine",
        "virt",

        "-bios",
        "default",

        "-nographic",

        "-serial",
        "mon:stdio",

        "--no-reboot",

        "-kernel",
    });

    // Use the built ELF directly
    qemu.addFileArg(kernel.getEmittedBin());

    run_step.dependOn(&qemu.step);
}
