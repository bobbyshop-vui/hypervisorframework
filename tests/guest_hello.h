/*
 * guest_hello.h — GENERATED, do not edit by hand.
 *
 * AArch64 machine code for tests/guest/hello.S, assembled with:
 *   clang --target=aarch64-none-elf -c tests/guest/hello.S -o hello.o
 *
 * The guest stores TOKEN to GUEST_TOKEN_ADDR, then executes UDF #0 so the
 * host observes a defined exception exit.
 */

#ifndef HV_GUEST_HELLO_H
#define HV_GUEST_HELLO_H

#include <stdint.h>

/* Guest physical address the token is written to. */
#define GUEST_TOKEN_ADDR 0x41000000ull
/* Value the guest writes. */
#define GUEST_TOKEN_VALUE 0x5a5a5a5a5a5a5a5aull

static const uint32_t kGuestHelloCode[] = {
    0xd2a82001, 0xd28b4b42, 0xf2ab4b42, 0xf9000022,
    0x00000000, 0x14000000,
};

#define GUEST_HELLO_WORDS 6
#define GUEST_HELLO_SIZE (GUEST_HELLO_WORDS * 4)

#endif /* HV_GUEST_HELLO_H */
