# ARMv5 AMI BMC (Linux 2.6.28) — release `v1.2.1-bmc-probes`

Target: **15.108.5.117** — **ARM926EJ-S** / **armv5tejl**, kernel **2.6.28.10-ami**.

## On-device libc (confirmed)

```sh
ls /lib/libc.so*
```

Reports **`/lib/libc.so.6` only** — the BMC runs **dynamic glibc**, not a uClibc-only rootfs. On this AMI image that is **`libc-2.11.3.so`** with dynamic loader **`ld-2.11.3.so`** (symlinks `libc.so.6` / `ld-linux.so.3`). Static musl/glibc builds can **SIGSEGV** in CRT even when **shared** glibc works.

**Measure glibc on the BMC** (no `file` required):

```sh
strings /lib/libc.so.6 | grep -E 'GNU C Library|version 2\.'
# optional: highest GLIBC_* the device libc exports
strings /lib/libc.so.6 | grep '^GLIBC_' | sort -Vu | tail -5
```

This BMC is **glibc 2.11.3** — our dynamic ELFs only require **`GLIBC_2.4`** / **`GLIBC_2.7`** symbols (see `checksums.txt`), which is within 2.11.3. Compare on-device vs binary:

```sh
strings /var/tmp/bmc_probe_e_glibc_dynamic_hello | grep '^GLIBC_' | sort -Vu | tail -3
```

If the binary needs e.g. `GLIBC_2.24` but the BMC libc only provides up to `GLIBC_2.7`, the dynamic loader prints a **version not found** error (not always SIGSEGV). Send both `strings` outputs.

## Try order (prioritized)

| Step | Binary | Link mode | What it tests |
|------|--------|-----------|----------------|
| **A** *(done)* | `bmc_probe_a_syscall_ok` | syscall only | CPU + loader independent of libc |
| **1** | `bmc_probe_e_glibc_dynamic_hello` | **dynamic glibc** | `printf` via **`/lib/libc.so.6`** + **`/lib/ld-linux.so.3`** |
| **2** | `netscanner_linux_armv5_nothread_dynamic_glibc` | **dynamic glibc** | Full NetScanner, `NETSCANNER_NO_PTHREAD` |
| **3** | `netscanner_linux_armv5_dynamic_glibc` | **dynamic glibc** + pthread | If #2 works and you need threads |
| *(compare static)* | `bmc_probe_b_musl_hello` | static musl | Same as v1.2.0 — likely SEGV on this image |
| *(compare static)* | `bmc_probe_d_uclibc_hello` | static uClibc | Wrong libc family if only `libc.so.6` on disk |
| *(optional)* | `bmc_probe_c_glibc26_hello` | static glibc 2.27 | CRT isolation |

**Do not set `LD_LIBRARY_PATH`** unless step **1** fails with “not found” for `libc.so.6` or `ld-linux.so.3` *and* those files exist under `/lib` (they should). Default dynamic linking must resolve:

- interpreter: **`/lib/ld-linux.so.3`**
- libc: **`/lib/libc.so.6`**

## Release download check (`ls -l`)

After download from **`v1.2.1-bmc-probes`**, byte sizes should match (upload corruption check):

| File | Bytes |
|------|------:|
| `bmc_probe_a_syscall_ok` | 796 |
| `bmc_probe_e_glibc_dynamic_hello` | **2844** |
| `netscanner_linux_armv5_nothread_dynamic_glibc` | **30556** |
| `netscanner_linux_armv5_dynamic_glibc` | 32008 |
| `bmc_probe_c_glibc26_hello` | 414896 |
| `bmc_probe_b_musl_hello` | 9252 *(if present; optional in CI)* |
| `bmc_probe_d_uclibc_hello` | 88584 *(optional)* |

Exact SHA-256 in `checksums.txt`. Use exact spellings: **`bmc_probe_e_glibc_dynamic_hello`** (not `bmc_brobe_…`).

## Commands

```sh
chmod 755 /var/tmp/bmc_probe_e_glibc_dynamic_hello \
  /var/tmp/netscanner_linux_armv5_nothread_dynamic_glibc \
  /var/tmp/netscanner_linux_armv5_dynamic_glibc
ls -l /var/tmp/bmc_probe_e_glibc_dynamic_hello /var/tmp/netscanner_linux_armv5_nothread_dynamic_glibc
/var/tmp/bmc_probe_e_glibc_dynamic_hello; echo rc=$?
/var/tmp/netscanner_linux_armv5_nothread_dynamic_glibc; echo rc=$?
```

If step **2** prints **Usage** and exits **1**:

```sh
/var/tmp/netscanner_linux_armv5_nothread_dynamic_glibc -h 127.0.0.1 -p 80 -t 500
```

Only if the loader cannot find libraries (unusual on this image):

```sh
LD_LIBRARY_PATH=/lib /var/tmp/bmc_probe_e_glibc_dynamic_hello; echo rc=$?
```

## How to read outcomes

| Result | Meaning |
|--------|---------|
| **E ok (prints hello)** | Use **dynamic glibc** NetScanner builds; static matrix is the wrong link model for this BMC. |
| **E fails: GLIBC_2.xx not found** | On-device glibc is **older** than our symbol floor; report BMC `strings /lib/libc.so.6` + binary `GLIBC_*` tail from `checksums.txt` — next build needs an older sysroot or on-device toolchain. |
| **E SEGV, static B/D SEGV** | Unlikely pure libc mismatch; may be **interpreter/ABI** — report whether `/lib/ld-linux.so.3` exists: `ls -l /lib/ld-linux*`. |
| **nothread dynamic ok** | Ship **`netscanner_linux_armv5_nothread_dynamic_glibc`** as primary armv5 BMC binary. |

## Build summary

| Artifact | Toolchain | Link |
|----------|-----------|------|
| `bmc_probe_e_glibc_dynamic_hello` | Bootlin glibc **2017.05** (glibc 2.24) | **dynamic**, `-march=armv5te -mfloat-abi=soft -marm` |
| `netscanner_linux_armv5_nothread_dynamic_glibc` | same | **dynamic**, `-DNETSCANNER_NO_PTHREAD` |
| `netscanner_linux_armv5_dynamic_glibc` | same | **dynamic**, `-pthread -ldl` |
| `bmc_probe_b_musl_hello` / `bmc_probe_d_uclibc_hello` | musl / uClibc | **static** (comparison) |

See `dist/checksums.txt` for sizes, SHA-256, and **GLIBC_\*** symbol tails. Project notes: Grok Build store `docs/netscanner-armv5-bmc-fix-matrix.md`.