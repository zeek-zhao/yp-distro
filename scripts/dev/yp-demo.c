/* M1-S7 / DES-008: minimal target binary for four-step E2E.
 * Compiled with SDK cross gcc (-g -O0) by build-demo.sh.
 * Prints YP_DEMO_MARKER on target (Step3 deploy assertion) and exposes
 * yp_demo_main() as a gdb breakpoint with source line (Step4). */
#include <stdio.h>

int yp_demo_main(void)
{
    printf("YP_DEMO_MARKER\n");
    return 0;
}

int main(void)
{
    return yp_demo_main();
}
