#include <boo/vt.h>
#include <stdio.h>
int main(void) {
    bool simd = false;
    BooResult r = boo_build_info(BOO_BUILD_INFO_SIMD, &simd);
    if (r != BOO_SUCCESS) return 1;
    printf("SIMD: %s\n", simd ? "yes" : "no");
    return 0;
}
