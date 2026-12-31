#include <assert.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

//! [key-encode]
int main() {
  // Create encoder
  BooKeyEncoder encoder;
  BooResult result = boo_key_encoder_new(NULL, &encoder);
  assert(result == BOO_SUCCESS);

  // Enable Kitty keyboard protocol with all features
  boo_key_encoder_setopt(encoder, BOO_KEY_ENCODER_OPT_KITTY_FLAGS,
                             &(uint8_t){BOO_KITTY_KEY_ALL});

  // Create and configure key event for Ctrl+C press
  BooKeyEvent event;
  result = boo_key_event_new(NULL, &event);
  assert(result == BOO_SUCCESS);
  boo_key_event_set_action(event, BOO_KEY_ACTION_PRESS);
  boo_key_event_set_key(event, BOO_KEY_C);
  boo_key_event_set_mods(event, BOO_MODS_CTRL);

  // Encode the key event
  char buf[128];
  size_t written = 0;
  result = boo_key_encoder_encode(encoder, event, buf, sizeof(buf), &written);
  assert(result == BOO_SUCCESS);

  // Use the encoded sequence (e.g., write to terminal)
  fwrite(buf, 1, written, stdout);

  // Cleanup
  boo_key_event_free(event);
  boo_key_encoder_free(encoder);
  return 0;
}
//! [key-encode]
