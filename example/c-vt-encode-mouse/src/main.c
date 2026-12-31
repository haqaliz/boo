#include <assert.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

//! [mouse-encode]
int main() {
  // Create encoder
  BooMouseEncoder encoder;
  BooResult result = boo_mouse_encoder_new(NULL, &encoder);
  assert(result == BOO_SUCCESS);

  // Configure SGR format with normal tracking
  boo_mouse_encoder_setopt(encoder, BOO_MOUSE_ENCODER_OPT_EVENT,
      &(BooMouseTrackingMode){BOO_MOUSE_TRACKING_NORMAL});
  boo_mouse_encoder_setopt(encoder, BOO_MOUSE_ENCODER_OPT_FORMAT,
      &(BooMouseFormat){BOO_MOUSE_FORMAT_SGR});

  // Set terminal geometry for coordinate mapping
  boo_mouse_encoder_setopt(encoder, BOO_MOUSE_ENCODER_OPT_SIZE,
      &(BooMouseEncoderSize){
          .size = sizeof(BooMouseEncoderSize),
          .screen_width = 800, .screen_height = 600,
          .cell_width = 10, .cell_height = 20,
      });

  // Create and configure a left button press event
  BooMouseEvent event;
  result = boo_mouse_event_new(NULL, &event);
  assert(result == BOO_SUCCESS);
  boo_mouse_event_set_action(event, BOO_MOUSE_ACTION_PRESS);
  boo_mouse_event_set_button(event, BOO_MOUSE_BUTTON_LEFT);
  boo_mouse_event_set_position(event,
      (BooMousePosition){.x = 50.0f, .y = 40.0f});

  // Encode the mouse event
  char buf[128];
  size_t written = 0;
  result = boo_mouse_encoder_encode(encoder, event,
      buf, sizeof(buf), &written);
  assert(result == BOO_SUCCESS);

  // Use the encoded sequence (e.g., write to terminal)
  fwrite(buf, 1, written, stdout);

  // Cleanup
  boo_mouse_event_free(event);
  boo_mouse_encoder_free(encoder);
  return 0;
}
//! [mouse-encode]
