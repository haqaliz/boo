#include <stdio.h>
#include <boo/vt.h>

//! [color-scheme-report-encode]
int main() {
  char buf[16];
  size_t written = 0;

  BooResult result = boo_color_scheme_report_encode(
      BOO_COLOR_SCHEME_DARK, buf, sizeof(buf), &written);

  if (result == BOO_SUCCESS) {
    printf("Encoded %zu bytes: ", written);
    fwrite(buf, 1, written, stdout);
    printf("\n");
  }

  return 0;
}
//! [color-scheme-report-encode]
