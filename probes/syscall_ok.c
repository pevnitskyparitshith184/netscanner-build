/* Probe A: raw syscalls only (no libc). Success => CPU can run our static ET_EXEC. */
#define SYS_write 4
#define SYS_exit  1

static void sys_exit(int code) {
    register long n asm("r7") = SYS_exit;
    register long a0 asm("r0") = code;
    asm volatile("swi #0" : "+r"(n) : "r"(a0) : "memory");
    for (;;)
        ;
}

static void sys_write(int fd, const char *buf, unsigned len) {
    register long n asm("r7") = SYS_write;
    register long a0 asm("r0") = fd;
    register long a1 asm("r1") = (long)buf;
    register long a2 asm("r2") = len;
    asm volatile("swi #0" : "+r"(n) : "r"(a0), "r"(a1), "r"(a2) : "memory");
}

void _start(void) {
    static const char msg[] = "probe A: syscall write ok\n";
    sys_write(1, msg, sizeof(msg) - 1);
    sys_exit(0);
}