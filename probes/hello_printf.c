/* Probes B/C/D: single printf then exit — isolates libc CRT vs NetScanner code. */
#include <stdio.h>

int main(void) {
    (void)printf("probe hello: printf ok\n");
    return 0;
}