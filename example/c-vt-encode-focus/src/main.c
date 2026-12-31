#include <stdio.h>
#include <boo/vt.h>

//! [focus-encode]
int main() {
  char buf[8];
  size_t written = 0;

  BooResult result = boo_focus_encode(
      BOO_FOCUS_GAINED, buf, sizeof(buf), &written);

  if (result == BOO_SUCCESS) {
    printf("Encoded %zu bytes: ", written);
    fwrite(buf, 1, written, stdout);
    printf("\n");
  }

  return 0;
}
//! [focus-encode]
