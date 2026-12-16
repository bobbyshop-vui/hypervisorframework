/*
 * hello.S — minimal AArch64 guest for the KVM end-to-end test.
 *
 * Writes a token word to a known guest-physical address, then executes UDF so
 * the host sees a defined exception exit. Assemble with:
 *
 *   clang --target=aarch64-none-elf -c tests/guest/hello.S -o hello.o
 *   llvm-objcopy -O binary --only-section=.text hello.o hello.bin
 *
 * The resulting bytes are embedded in tests/guest_hello.h.
 */
    .section .text
    .global _start
_start:
    /* x1 = token address (guest physical) */
    movz    x1, #0x4100, lsl #16
    /* x2 = token value 0x5a5a5a5a */
    movz    x2, #0x5a5a
    movk    x2, #0x5a5a, lsl #16
    /* store token: str x2, [x1] */
    str     x2, [x1]
    /* udf #0 -> escalates as an undefined-instruction exception */
    udf     #0
1:  b       1b
