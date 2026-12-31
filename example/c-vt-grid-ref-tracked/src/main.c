#include <assert.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

//! [grid-ref-tracked]
static uint32_t codepoint_at_tracked_ref(BooTrackedGridRef tracked) {
  BooGridRef snapshot = BOO_INIT_SIZED(BooGridRef);
  BooResult result = boo_tracked_grid_ref_snapshot(tracked, &snapshot);
  assert(result == BOO_SUCCESS);

  BooCell cell;
  result = boo_grid_ref_cell(&snapshot, &cell);
  assert(result == BOO_SUCCESS);

  bool has_text = false;
  boo_cell_get(cell, BOO_CELL_DATA_HAS_TEXT, &has_text);
  assert(has_text);

  uint32_t codepoint = 0;
  boo_cell_get(cell, BOO_CELL_DATA_CODEPOINT, &codepoint);
  return codepoint;
}

int main() {
  BooTerminal terminal;
  BooResult result = boo_terminal_new(NULL, &terminal, 8, 3);
  assert(result == BOO_SUCCESS);

  const char *text = "alpha\r\n"
                     "bravo\r\n"
                     "charlie";
  boo_terminal_vt_write(
      terminal, (const uint8_t *)text, strlen(text));

  BooTrackedGridRef tracked = NULL;
  BooPoint alpha = {
    .tag = BOO_POINT_TAG_ACTIVE,
    .value = { .coordinate = { .x = 0, .y = 0 } },
  };
  result = boo_terminal_grid_ref_track(terminal, alpha, &tracked);
  assert(result == BOO_SUCCESS);

  // Writing another line scrolls the original "alpha" row into scrollback.
  // The tracked ref still follows the same cell.
  const char *more = "\r\ndelta";
  boo_terminal_vt_write(
      terminal, (const uint8_t *)more, strlen(more));

  assert(boo_tracked_grid_ref_has_value(tracked));
  printf("tracked codepoint after scroll: %c\n",
      (char)codepoint_at_tracked_ref(tracked));

  BooPointCoordinate screen = {0};
  result = boo_tracked_grid_ref_point(
      tracked, BOO_POINT_TAG_SCREEN, &screen);
  assert(result == BOO_SUCCESS);
  printf("tracked screen point: %u,%u\n", screen.x, screen.y);

  // Resetting the terminal discards the old grid contents. The tracked
  // handle remains valid, but no longer has a meaningful location.
  boo_terminal_reset(terminal);
  assert(!boo_tracked_grid_ref_has_value(tracked));

  BooGridRef discarded = BOO_INIT_SIZED(BooGridRef);
  result = boo_tracked_grid_ref_snapshot(tracked, &discarded);
  assert(result == BOO_NO_VALUE);

  // The same handle can be moved to a new point after it loses its value.
  const char *replacement = "echo";
  boo_terminal_vt_write(
      terminal, (const uint8_t *)replacement, strlen(replacement));

  BooPoint echo = {
    .tag = BOO_POINT_TAG_ACTIVE,
    .value = { .coordinate = { .x = 0, .y = 0 } },
  };
  result = boo_tracked_grid_ref_set(tracked, terminal, echo);
  assert(result == BOO_SUCCESS);
  assert(boo_tracked_grid_ref_has_value(tracked));
  printf("tracked codepoint after reset/set: %c\n",
      (char)codepoint_at_tracked_ref(tracked));

  boo_tracked_grid_ref_free(tracked);
  boo_terminal_free(terminal);
  return 0;
}
//! [grid-ref-tracked]
