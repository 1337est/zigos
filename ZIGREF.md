# zigref.md — Zig notes for kernel / OS work

This is a **systems-focused** consolidation of the Zig language reference sections you pasted: operators/overflow, arrays+slices+pointers, blocks and control-flow-as-expressions, casting and peer type resolution, comptime, key builtins, build modes, illegal behavior, and memory/allocators.

**Official reference (link):**

```text
https://ziglang.org/documentation/master/
```

---

## 1) Operators: no overloading + explicit overflow choices

Zig has **no operator overloading**: every operator always means what the language defines (great for auditing kernel code).

For **integer arithmetic**, you must choose overflow behavior:

- **Checked (default)**: `+  -  *  /` may overflow → **safety-checked Illegal Behavior** in safe modes (panic); unchecked in `ReleaseFast/ReleaseSmall`.
- **Wrapping**: `+%  -%  *%  -%x` wraps two’s-complement.
- **Saturating**: `+|  -|  *|` clamps at min/max.
- Overflow-detecting builtins: `@addWithOverflow`, `@subWithOverflow`, `@mulWithOverflow`, `@shlWithOverflow`.

Example: defend against overflow without panicking:

```zig
const ov = @addWithOverflow(@as(u32, 0xffff_ffff), 1);
if (ov[1] != 0) {
    // handle overflow (ov[0] contains wrapped bits)
} else {
    const sum: u32 = ov[0];
    _ = sum;
}
```

**Shifts**: `<<` / `>>` have extra rules: shift amount must be comptime-known or have a “log2 bits” type; exact shifting uses `@shlExact` / `@shrExact` which trap on shifted-out bits.

---

## 2) Arrays, slices, and pointers (the “where are the bytes?” core)

### Arrays
- Type includes length: `[N]T`.
- Array literal: `[_]u8{ 'h','e','l','l','o' }` (`[_]` infers `N`).
- Array concatenation / repetition are **compile-time only**:
  - `a ++ b` (concat)
  - `pat ** 3` (repeat)
- String literals are **pointers to arrays** (and sentinel-terminated by `0` at compile-time).

### Slices
- `[]T` is a **fat pointer**: `{ ptr: [*]T, len: usize }`.
- Runtime length; bounds checks when using `slice[i]` in safe modes.
- Slice syntax `array[start..end]` creates slices; if both indices are comptime-known, you may get `*[len]T` (pointer-to-array) instead of `[]T`.

### Pointers (two main kinds)
- `*T` single-item pointer (no pointer arithmetic).
- `[*]T` many-item pointer (supports pointer arithmetic + indexing).

For kernel work: prefer `[]T` for safety + clarity; drop to `[*]T` when you truly need C-style pointer math.

```zig
var array = [_]u8{1,2,3,4,5};
const slice: []u8 = array[1..4]; // len = 3
const many: [*]u8 = slice.ptr;   // raw pointer, no bounds checks on indexing
```

### Sentinel-terminated arrays / slices / pointers (C interop + strings)
- Array with sentinel: `[N:x]T` (sentinel at `array[N]`).
- Slice with sentinel: `[:x]T` (len known at runtime; sentinel guaranteed at `slice[len]`).
- Pointer with sentinel: `[*:x]T` (len discovered by scanning for sentinel).

Example: C `printf` wants `[*:0]const u8`:

```zig
pub extern "c" fn printf(format: [*:0]const u8, ...) c_int;

_ = printf("Hello, world!\n"); // OK
```

---

## 3) Alignment + volatile (MMIO correctness)

### Alignment
- Every type has an ABI alignment; get it with `@alignOf(T)`.
- Pointers can carry alignment: `*align(4) u32`.
- You can *reduce* alignment implicitly (bigger → smaller). To *increase* alignment, use `@alignCast`, which inserts a safety check.

```zig
fn readU32Aligned(bytes: []u8) u32 {
    const slice4 = bytes[0..4];
    // Promise alignment; panics in safe modes if false.
    const aligned: []align(4) u8 = @alignCast(slice4);
    return @import("std").mem.bytesAsSlice(u32, aligned)[0];
}
```

### volatile
`volatile` is for **memory-mapped I/O** (loads/stores must happen and in order). It is *not* for threading.

```zig
const UART0: *volatile u8 = @ptrFromInt(0x1000_0000);
UART0.* = 'A';         // volatile store
const b = UART0.*;     // volatile load
_ = b;
```

---

## 4) Blocks are expressions (and labels matter a lot)

Blocks:
- Limit scope (like C), **and** can produce values.

```zig
const x = blk: {
    // ... do work
    break :blk 1234; // value of the block expression
};
```

This pattern becomes super common in kernels:
- for “single-exit” init routines,
- for structured error cleanup (when combined with `errdefer`),
- for small state machines (sometimes with labeled `switch` + `continue`).

Zig also **forbids shadowing**: you can’t “hide” an identifier in the same scope chain. This reduces “what does `x` mean here?” bugs.

---

## 5) Errors: error unions + `try`/`catch` + `errdefer`

### Error union type
`E!T` means “either an error in E, or a T”.

- `try expr` → if error, return it from the current function; else unwrap.
- `expr catch fallback` → default value (or `noreturn`).
- `errdefer` → run cleanup only when leaving scope via error.

Kernel-style resource acquisition + cleanup:

```zig
fn initDriver(alloc: @import("std").mem.Allocator) !*u8 {
    const buf = try alloc.alloc(u8, 4096);
    errdefer alloc.free(buf); // only on error paths

    // ... more setup that may fail
    return buf;
}
```

Because error handling is built into the type system, Zig can:
- force you to handle errors (or explicitly crash with `catch unreachable`),
- give better diagnostics and (optionally) error return traces.

---

## 6) Casting: coercion vs explicit casts vs peer type resolution

### Type coercion (implicit)
Only happens when it’s **safe + unambiguous**:
- integer/float widening,
- adding qualifiers (`*T` → `*const T`, etc.),
- array pointer → slice (`*[N]T` → `[]T`), etc.

### Explicit casts (builtins)
Used when the compiler should not guess.
Common ones for systems code:

- `@as(T, x)` — explicit coercion target
- `@intCast(x)` — range-checked integer cast (traps in safe modes)
- `@truncate(x)` — drop high bits (well-defined)
- `@bitCast(x)` — reinterpret bits (size must match; no pointers)
- `@ptrCast(x)` / `@ptrFromInt(addr)` / `@intFromPtr(ptr)` — raw pointer conversions
- `@enumFromInt(x)` / `@intFromEnum(e)` — enum ↔ integer (enum cast checks validity)

### Peer type resolution
Happens in `if`, `switch`, loops-as-expressions, some binary ops: Zig picks a type both sides can coerce into.

Kernel implication: mixed integer widths can silently “choose” a larger type; be explicit with `@as` if you want a specific width.

---

## 7) Result Location Semantics (RLS): “initialize directly where it will live”

This is a Zig-unique, very systems-relevant concept:

- The compiler tries to construct aggregates **directly into their destination memory** (no temporary + memcpy), when possible.
- This helps performance and enables “pinned” patterns, but it means some initializers can *interfere* with reading from the destination during assignment.

Classic gotcha: swapping via array initializer fails:

```zig
var a: [2]u32 = .{ 1, 2 };
a = .{ a[1], a[0] }; // NOT a swap under RLS
```

Correct swap:

```zig
var tmp = a[0];
a[0] = a[1];
a[1] = tmp;
```

Rule of thumb for kernels: if the RHS reads from the same aggregate you’re assigning to, don’t assume a temporary exists—create one explicitly.

---

## 8) `comptime`: compile-time execution as a language feature (not macros)

Zig’s “secret weapon” for kernels and bare metal:

- Types are first-class but must be used in comptime contexts.
- `comptime` parameters implement generics (“compile-time duck typing”).
- `inline for` / `inline while` unroll at compile time.
- `@typeInfo` and friends enable reflection-driven code generation.

Example: generic max that changes behavior based on type:

```zig
fn max(comptime T: type, a: T, b: T) T {
    if (T == bool) return a or b;
    return if (a > b) a else b;
}
```

Example: container-level constants are implicitly comptime and can precompute tables (handy for schedulers, paging tables, lookup maps, etc.).

---

## 9) Zero-bit types (`void`, `u0`, empty structs) and why you should care

Some types have `@sizeOf(...) == 0` (only one possible value), so the compiler can erase storage and code:

- `void`
- `u0` / `i0`
- `[0]T`, `@Vector(0, T)`, etc.
- enums with one tag
- structs with only zero-bit fields

Kernel use: “set” data structures.

```zig
var map = std.AutoHashMap(u32, void).init(alloc);
try map.put(42, {}); // value occupies 0 bytes
```

Also: Zig enforces “no ignored values” except `void`. If you truly want to ignore something, assign to `_`.

---

## 10) Build modes + runtime safety + “Illegal Behavior”

Zig’s “Illegal Behavior” (IB) is the umbrella for things like:
- out-of-bounds, unwrap null/error, invalid casts, division by zero,
- union field mismatch,
- pointer alignment violations,
- integer overflow in checked ops, etc.

What happens depends on build mode:

- **Debug / ReleaseSafe**: many IBs are safety-checked at runtime → panic with trace.
- **ReleaseFast / ReleaseSmall**: safety checks usually off → the same IB becomes “anything can happen”.

You can override locally:

```zig
@setRuntimeSafety(true);  // force checks in a scope
@setRuntimeSafety(false); // forbid checks in a scope
```

Kernel takeaway:
- Run with safety on during bring-up.
- Use `ReleaseFast` carefully; keep explicit checks around MMU boundaries, user pointers, and device memory.

---

## 11) Memory + allocators: Zig gives you the policy knobs

Zig has **no GC** and (by convention) **no global default allocator**. APIs that allocate typically accept an `Allocator`.

Kernel implications:
- you’ll likely implement your own allocator(s) (page allocator, slab, arena per task, etc.),
- you’ll want clear ownership/lifetime rules in your APIs (“caller owns”, “valid until next resize”, etc.).

Also remember the “where are the bytes?” rules:
- string literals and comptime-known `const` live in global rodata,
- locals (`var` inside functions) live on the stack,
- top-level `var` lives in global data,
- `allocator.alloc` depends on the allocator implementation.

---

## 12) Compilation model + entry points (important for kernels)

- Each file is effectively a `struct { ... }` (files can have fields).
- Modules form a dependency graph; `@import("root")` refers to your root module.
- The standard library looks for special declarations in the root file:
  - `main` (usual entry)
  - `_start` (override startup)
  - `panic` (custom panic handlers)
  - `std_options` (configure std behaviors)

For kernel/bare-metal you typically provide your own `_start` and avoid libc startup.

---

## 13) Inline assembly (when you must own the machine code)

Zig supports inline assembly as an expression, with explicit:
- outputs,
- inputs,
- clobbers.

And “global assembly” inside comptime blocks.

Kernel use cases: context switches, special registers, interrupt/trap frames, early boot.

Rule: **missing clobbers is unchecked Illegal Behavior** — be meticulous.

---

## 14) Builtins you’ll reach for in low-level code (short list)

- Int/ptr: `@intCast`, `@truncate`, `@bitCast`, `@ptrCast`, `@ptrFromInt`, `@intFromPtr`
- Layout: `@sizeOf`, `@alignOf`, `@offsetOf`, `@bitOffsetOf`, `@typeInfo`
- Safety / compile-time: `@setRuntimeSafety`, `@compileError`, `@compileLog`, `@inComptime`
- Overflow: `@addWithOverflow`, `@subWithOverflow`, `@mulWithOverflow`, `@shlWithOverflow`
- Control: `@panic`, `@trap`, `@breakpoint`, `unreachable`
- SIMD: `@Vector`, `@splat`, `@shuffle`, `@reduce`

---

## Suggested “kernel style” Zig habits (pragmatic)

- Pick overflow behavior explicitly (checked vs wrapping vs saturating) depending on invariants.
- Use slices for anything with a known length; only drop to `[*]T` for raw hardware buffers / FFI.
- Use `*volatile T` for MMIO; don’t confuse volatile with atomics/threading.
- Make ownership explicit in function signatures and docs; prefer `errdefer` for cleanup.
- When correctness depends on “temporary value exists”, create one—don’t assume.
- Keep safety checks on during early boot and bring-up; narrow `@setRuntimeSafety(false)` to proven hotspots.
