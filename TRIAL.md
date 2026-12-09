# ARMv5 AMI BMC (Linux 2.6.28) — libc probe release `v1.2.0-bmc-probes`

Target: **15.108.5.117** — **ARM926EJ-S** / **armv5tejl**, kernel **2.6.28.10-ami**.

**v1.1 matrix result:** all full `netscanner_linux_armv5_*` variants **SIGSEGV** on first instruction in libc/CRT (including `netscanner_linux_armv5_nothread_musl`). **Probe A** (syscall-only write) **works**.

This release ships **minimal static ELFs** (all **non-PIE**, `-march=armv5te -mfloat-abi=soft -marm`) to isolate **which libc** can start on the BMC.

## Try order (on BMC)

| Step | Binary | What it tests |
|------|--------|----------------|
| **A** *(confirm)* | `bmc_probe_a_syscall_ok` | Raw **write(2)+exit** — no libc *(you already passed)* |
| **1** | `bmc_probe_b_musl_hello` | **musl** CRT + one `printf` |
| **2** | `bmc_probe_d_uclibc_hello` | **uClibc** (Bootlin 2017.05) CRT + one `printf` |
| **3** | `netscanner_linux_armv5_nothread_uclibc` | Full **NetScanner** linked **uClibc**, `NETSCANNER_NO_PTHREAD` |
| *(optional)* | `bmc_probe_c_glibc26_hello` | Older **glibc** (~2.27 static) + `printf` — compare if B/D differ |

## Commands

Upload all files to `/var/tmp/` then:

```sh
chmod 755 /var/tmp/bmc_probe_b_musl_hello /var/tmp/bmc_probe_d_uclibc_hello /var/tmp/netscanner_linux_armv5_nothread_uclibc
/var/tmp/bmc_probe_b_musl_hello; echo rc=$?
/var/tmp/bmc_probe_d_uclibc_hello; echo rc=$?
/var/tmp/netscanner_linux_armv5_nothread_uclibc; echo rc=$?
```

Optional glibc hello:

```sh
/var/tmp/bmc_probe_c_glibc26_hello; echo rc=$?
```

If step **3** prints **Usage** and exits **1** (no args), run a scan:

```sh
/var/tmp/netscanner_linux_armv5_nothread_uclibc -h 127.0.0.1 -p 80 -t 500
```

## How to read outcomes

| Result | Meaning |
|--------|---------|
| **A ok, B SEGV** | CPU/link flags OK; **musl static CRT** incompatible with this 2.6.28 image → prefer **uClibc** build (step 2–3). |
| **B ok** | **musl** can run user programs here → v1.1 musl NetScanner crash is likely **our binary size/init**, not musl itself; still try **E** if musl NetScanner failed. |
| **D ok, B SEGV** | **uClibc** matches BMC userspace; use **`netscanner_linux_armv5_nothread_uclibc`**. |
| **D SEGV** | Neither musl nor this uClibc CRT runs — report `echo rc=$?` for B and D; may need **dynamic** link against BMC `/lib` or even older uClibc. |
| **E ok (usage)** | Fixed: ship **uClibc nothread** as primary armv5 BMC binary. |
| **C ok, B/D SEGV** | Only older **glibc** static works — retry v1.1 `netscanner_linux_armv5_glibc26` / nothread glibc variants. |

## Build flags (repro)

| Artifact | Toolchain |
|----------|-----------|
| `bmc_probe_a_syscall_ok` | Debian `arm-linux-gnueabi-gcc`, `-nostdlib -static` |
| `bmc_probe_b_musl_hello` | musl.cc armv5l, `-static -Wl,-no-pie -fno-pie` |
| `bmc_probe_c_glibc26_hello` | Bootlin glibc 2018.11 static |
| `bmc_probe_d_uclibc_hello` | Bootlin uClibc **2017.05** stable static |
| `netscanner_linux_armv5_nothread_uclibc` | Bootlin uClibc 2017.05, `-DNETSCANNER_NO_PTHREAD` |

See `dist/checksums.txt` for **byte sizes** and **SHA-256**. Project notes: `docs/netscanner-armv5-bmc-fix-matrix.md` in the Grok Build store.