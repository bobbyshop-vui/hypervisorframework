# Vendored Linux UAPI headers (arm64)

Minimal, unmodified subset of the Linux userspace API headers, vendored so the
KVM backend (`Hypervisor/src/backend/hv_backend_linux.c`) builds on a host that
does not already provide `linux-kernel-headers`, and so the Xcode project can
index the KVM ABI.

Source: Ubuntu `linux-libc-dev` 6.8.0-155.155 (arm64).
These are the Linux UAPI headers, licensed `GPL-2.0 WITH Linux-syscall-note`,
which explicitly permits inclusion in non-GPL programs.

Only the 20 headers actually reachable from `linux/kvm.h` for arm64 are kept;
regenerate the list with:

    clang -M -D__linux__=1 -D__aarch64__=1 \
          -IHypervisor -IHypervisor/src -IHypervisor/vendor/linux-uapi \
          Hypervisor/src/backend/hv_backend_linux.c
