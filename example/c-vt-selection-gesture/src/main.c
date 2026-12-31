#include <assert.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

//! [selection-gesture-main]
static void vt_write(BooTerminal terminal, const char *s) {
  boo_terminal_vt_write(terminal, (const uint8_t *)s, strlen(s));
}

static BooGridRef ref_at(BooTerminal terminal, uint16_t x, uint16_t y) {
  BooGridRef ref = BOO_INIT_SIZED(BooGridRef);
  BooPoint point = {
    .tag = BOO_POINT_TAG_ACTIVE,
    .value = { .coordinate = { .x = x, .y = y } },
  };

  BooResult result = boo_terminal_grid_ref(terminal, point, &ref);
  assert(result == BOO_SUCCESS);
  return ref;
}

static void print_selection(
    BooTerminal terminal,
    const char *label,
    const BooSelection *selection) {
  BooTerminalSelectionFormatOptions opts =
      BOO_INIT_SIZED(BooTerminalSelectionFormatOptions);
  opts.emit = BOO_FORMATTER_FORMAT_PLAIN;
  opts.trim = true;
  opts.selection = selection;

  uint8_t *buf = NULL;
  size_t len = 0;
  BooResult result = boo_terminal_selection_format_alloc(
      terminal, NULL, opts, &buf, &len);
  assert(result == BOO_SUCCESS);

  printf("%s: ", label);
  fwrite(buf, 1, len, stdout);
  printf("\n");

  boo_free(NULL, buf, len);
}

static BooSelectionGestureEvent new_event(
    BooSelectionGestureEventType type) {
  BooSelectionGestureEvent event = NULL;
  BooResult result = boo_selection_gesture_event_new(NULL, &event, type);
  assert(result == BOO_SUCCESS);
  return event;
}

int main() {
  BooTerminal terminal;
  BooResult result = boo_terminal_new(NULL, &terminal, 20, 4);
  assert(result == BOO_SUCCESS);

  vt_write(terminal, "hello world\r\nsecond line");

  BooSelectionGesture gesture = NULL;
  result = boo_selection_gesture_new(NULL, &gesture);
  assert(result == BOO_SUCCESS);

  BooSelectionGestureEvent press =
      new_event(BOO_SELECTION_GESTURE_EVENT_TYPE_PRESS);
  BooSelectionGestureEvent drag =
      new_event(BOO_SELECTION_GESTURE_EVENT_TYPE_DRAG);
  BooSelectionGestureEvent release =
      new_event(BOO_SELECTION_GESTURE_EVENT_TYPE_RELEASE);
  BooSelectionGestureEvent deep_press =
      new_event(BOO_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS);

  BooSelectionGestureGeometry geometry = {
    .columns = 20,
    .cell_width = 10,
    .padding_left = 0,
    .screen_height = 40,
  };

  // Press in the first cell. A normal single press records the click anchor but
  // doesn't produce a selection yet, so we discard the optional output.
  BooGridRef press_ref = ref_at(terminal, 0, 0);
  result = boo_selection_gesture_event_set(
      press, BOO_SELECTION_GESTURE_EVENT_OPT_REF, &press_ref);
  assert(result == BOO_SUCCESS);

  BooSurfacePosition press_pos = { .x = 2, .y = 8 };
  result = boo_selection_gesture_event_set(
      press, BOO_SELECTION_GESTURE_EVENT_OPT_POSITION, &press_pos);
  assert(result == BOO_SUCCESS);

  result = boo_selection_gesture_event(
      gesture, terminal, press, NULL);
  assert(result == BOO_NO_VALUE);

  // Drag across "hello". The drag event returns a selection snapshot that the
  // embedder can apply to its UI, copy, or format immediately.
  BooGridRef drag_ref = ref_at(terminal, 4, 0);
  result = boo_selection_gesture_event_set(
      drag, BOO_SELECTION_GESTURE_EVENT_OPT_REF, &drag_ref);
  assert(result == BOO_SUCCESS);

  BooSurfacePosition drag_pos = { .x = 46, .y = 8 };
  result = boo_selection_gesture_event_set(
      drag, BOO_SELECTION_GESTURE_EVENT_OPT_POSITION, &drag_pos);
  assert(result == BOO_SUCCESS);

  result = boo_selection_gesture_event_set(
      drag, BOO_SELECTION_GESTURE_EVENT_OPT_GEOMETRY, &geometry);
  assert(result == BOO_SUCCESS);

  BooSelection selection = BOO_INIT_SIZED(BooSelection);
  result = boo_selection_gesture_event(
      gesture, terminal, drag, &selection);
  assert(result == BOO_SUCCESS);
  print_selection(terminal, "drag", &selection);

  // Release updates gesture state but never produces a selection.
  result = boo_selection_gesture_event_set(
      release, BOO_SELECTION_GESTURE_EVENT_OPT_REF, &drag_ref);
  assert(result == BOO_SUCCESS);
  result = boo_selection_gesture_event(
      gesture, terminal, release, NULL);
  assert(result == BOO_NO_VALUE);

  bool dragged = false;
  result = boo_selection_gesture_get(
      gesture, terminal, BOO_SELECTION_GESTURE_DATA_DRAGGED, &dragged);
  assert(result == BOO_SUCCESS);
  printf("dragged: %s\n", dragged ? "true" : "false");

  // Deep press uses the active click anchor to select the surrounding word.
  boo_selection_gesture_reset(gesture, terminal);
  BooGridRef world_ref = ref_at(terminal, 6, 0);
  result = boo_selection_gesture_event_set(
      press, BOO_SELECTION_GESTURE_EVENT_OPT_REF, &world_ref);
  assert(result == BOO_SUCCESS);
  result = boo_selection_gesture_event(
      gesture, terminal, press, NULL);
  assert(result == BOO_NO_VALUE);

  result = boo_selection_gesture_event(
      gesture, terminal, deep_press, &selection);
  assert(result == BOO_SUCCESS);
  print_selection(terminal, "deep press", &selection);

  boo_selection_gesture_event_free(deep_press);
  boo_selection_gesture_event_free(release);
  boo_selection_gesture_event_free(drag);
  boo_selection_gesture_event_free(press);
  boo_selection_gesture_free(gesture, terminal);
  boo_terminal_free(terminal);
  return 0;
}
//! [selection-gesture-main]
