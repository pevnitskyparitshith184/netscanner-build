# ARMv5 AMI BMC (Linux 2.6.28) — trial matrix

Target profile (from field diagnostics): **ARM926EJ-S**, **armv5tejl**, kernel **2.6.28.10-ami**, ASPEED AST2400EVB. The published `netscanner_linux_armv5` (v1.0.0-class **Debian glibc static** build) **SIGSEGV** immediately, including with no arguments (`argc` too small for `-h`).

## Suggested try order on `15.108.5.117`

Run each binary from `/var/tmp/` (or similar writable path). All need `chmod +x` after upload.

| Order | File | Hypothesis tested |
|------:|------|-------------------|
| **1** | `netscanner_linux_armv5_nothread_musl` | Modern **pthread** CRT / thread pool init incompatible with 2.6.28; **musl** avoids heavy glibc pthread startup |
| **2** | `netscanner_linux_armv5_musl` | **musl** libc + static link; pthread path still works on old kernel |
| **3** | `netscanner_linux_armv5_nothread_glibc` | Same as #1 but keeps **glibc** (isolates pthread vs libc) |
| **4** | `netscanner_linux_armv5_glibc26` | **Older glibc** (Bootlin 2018.11 ≈ glibc 2.27-era static) vs modern Debian cross-GCC 13 |
| **5** | `netscanner_linux_armv5_soft` | Wrong **CPU flags** (Thumb-only / VFP / wrong `-march`) |
| **6** | `netscanner_linux_armv5_noldl` | **`-ldl`** pulls unused dynamic-loader glue that breaks on minimal images |
| **7** | `netscanner_linux_armv5` | **Baseline** (reproduces original failure for comparison) |

Optional extras: `netscanner_linux_armv5_musl_noldl` (musl without `-ldl`; should match `*_musl` if `-ldl` was unused).

## Commands to run on the BMC

```sh
chmod +x /var/tmp/netscanner_linux_armv5_nothread_musl
/var/tmp/netscanner_linux_armv5_nothread_musl
```

Expect **usage text** and exit code `1` (no `-h`). If that works:

```sh
/var/tmp/netscanner_linux_armv5_nothread_musl -h 127.0.0.1 -p 80 -t 500
```

Remote tooling may report exit code **35584** (= `139 << 8`) for SIGSEGV; treat any immediate crash the same as the baseline.

## Build-host validation (what we could verify)

- `file` + `readelf -A`: **ARM**, **v5T**, **soft-float** where applicable.
- `qemu-arm-static` smoke on Ubuntu 24.04: usage line and a localhost scan work for several variants.

**Limitation:** QEMU user-mode emulates a newer guest kernel behavior than **2.6.28**. A binary that passes QEMU may still fail on the BMC, and a fix for 2.6.28 is only confirmed on the device.

## Symptom → hypothesis map

| Observation | Likely cause | Artifact |
|---------------|--------------|----------|
| SIGSEGV before any output, even `argv` usage path | CRT / libc init (glibc static + pthread TLS) | `*_musl`, `*_nothread_*`, `*_glibc26` |
| SIGSEGV only when scanning (many threads) | pthread / futex / thread stack | `*_nothread_musl` vs `*_musl` |
| Illegal instruction | Thumb-only or VFP codegen | `*_soft`, `*_musl` (explicit `-marm -mfloat-abi=soft`) |
| Crash only with baseline link flags | `-ldl` on static glibc | `*_noldl` |
| musl shows `static-pie` on host | **PIE** unsupported on very old kernels | musl builds use `-Wl,-no-pie` in this release |

See also: Project store doc `docs/netscanner-armv5-bmc-fix-matrix.md`.