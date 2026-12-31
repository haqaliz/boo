#include <assert.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

/// Helper: resolve a style color to an RGB value using the palette.
static BooColorRgb resolve_color(BooStyleColor color,
                                     const BooRenderStateColors* colors,
                                     BooColorRgb fallback) {
  switch (color.tag) {
    case BOO_STYLE_COLOR_RGB:
      return color.value.rgb;
    case BOO_STYLE_COLOR_PALETTE:
      return colors->palette[color.value.palette];
    default:
      return fallback;
  }
}

int main(void) {
  BooResult result;

  //! [render-state-update]
  // Create a terminal and render state, then update the render state
  // from the terminal. The render state captures a snapshot of everything
  // needed to draw a frame.
  BooTerminal terminal = NULL;
  result = boo_terminal_new(NULL, &terminal, 40, 5);
  assert(result == BOO_SUCCESS);

  BooRenderState render_state = NULL;
  result = boo_render_state_new(NULL, &render_state);
  assert(result == BOO_SUCCESS);

  // Feed some styled content into the terminal.
  const char* content =
      "Hello, \033[1;32mworld\033[0m!\r\n"     // bold green "world"
      "\033[4munderlined\033[0m text\r\n"       // underlined text
      "\033[38;2;255;128;0morange\033[0m\r\n";  // 24-bit orange fg
  boo_terminal_vt_write(
      terminal, (const uint8_t*)content, strlen(content));

  // Select "underlined" on the second row. Render state exposes this
  // later as a row-local selected cell range.
  BooGridRef selection_start = BOO_INIT_SIZED(BooGridRef);
  BooPoint selection_start_pt = {
      .tag = BOO_POINT_TAG_ACTIVE,
      .value = { .coordinate = { .x = 0, .y = 1 } },
  };
  result = boo_terminal_grid_ref(
      terminal, selection_start_pt, &selection_start);
  assert(result == BOO_SUCCESS);

  BooGridRef selection_end = BOO_INIT_SIZED(BooGridRef);
  BooPoint selection_end_pt = {
      .tag = BOO_POINT_TAG_ACTIVE,
      .value = { .coordinate = { .x = 9, .y = 1 } },
  };
  result = boo_terminal_grid_ref(terminal, selection_end_pt, &selection_end);
  assert(result == BOO_SUCCESS);

  BooSelection selection = BOO_INIT_SIZED(BooSelection);
  selection.start = selection_start;
  selection.end = selection_end;
  result = boo_terminal_set(
      terminal, BOO_TERMINAL_OPT_SELECTION, &selection);
  assert(result == BOO_SUCCESS);

  result = boo_render_state_update(render_state, terminal);
  assert(result == BOO_SUCCESS);
  //! [render-state-update]

  //! [render-dirty-check]
  // Check the global dirty state to decide how much work the renderer
  // needs to do. After rendering, reset it to false.
  BooRenderStateDirty dirty;
  result = boo_render_state_get(
      render_state, BOO_RENDER_STATE_DATA_DIRTY, &dirty);
  assert(result == BOO_SUCCESS);

  switch (dirty) {
    case BOO_RENDER_STATE_DIRTY_FALSE:
      printf("Frame is clean, nothing to draw.\n");
      break;
    case BOO_RENDER_STATE_DIRTY_PARTIAL:
      printf("Partial redraw needed.\n");
      break;
    case BOO_RENDER_STATE_DIRTY_FULL:
      printf("Full redraw needed.\n");
      break;
  }
  //! [render-dirty-check]

  //! [render-colors]
  // Retrieve colors (background, foreground, palette) from the render
  // state. These are needed to resolve palette-indexed cell colors.
  BooRenderStateColors colors =
      BOO_INIT_SIZED(BooRenderStateColors);
  result = boo_render_state_get(
      render_state, BOO_RENDER_STATE_DATA_COLORS, &colors);
  assert(result == BOO_SUCCESS);

  printf("Background: #%02x%02x%02x\n",
         colors.background.r, colors.background.g, colors.background.b);
  printf("Foreground: #%02x%02x%02x\n",
         colors.foreground.r, colors.foreground.g, colors.foreground.b);
  //! [render-colors]

  //! [render-cursor]
  // Read all cursor state in one call.
  BooRenderStateCursor cursor =
      BOO_INIT_SIZED(BooRenderStateCursor);
  result = boo_render_state_get(
      render_state, BOO_RENDER_STATE_DATA_CURSOR, &cursor);
  assert(result == BOO_SUCCESS);

  if (cursor.visible && cursor.viewport_has_value) {
    const char* style_name = "unknown";
    switch (cursor.visual_style) {
      case BOO_RENDER_STATE_CURSOR_VISUAL_STYLE_BAR:
        style_name = "bar";
        break;
      case BOO_RENDER_STATE_CURSOR_VISUAL_STYLE_BLOCK:
        style_name = "block";
        break;
      case BOO_RENDER_STATE_CURSOR_VISUAL_STYLE_UNDERLINE:
        style_name = "underline";
        break;
      case BOO_RENDER_STATE_CURSOR_VISUAL_STYLE_BLOCK_HOLLOW:
        style_name = "hollow";
        break;
    }
    printf("Cursor at (%u, %u), style: %s\n",
           cursor.viewport_x, cursor.viewport_y, style_name);
  }
  //! [render-cursor]

  //! [render-row-iterate]
  // Iterate rows via the row iterator. For each dirty row, iterate its
  // cells, read codepoints/graphemes and styles, and emit ANSI-colored
  // output as a simple "renderer".
  BooRenderStateRowIterator row_iter = NULL;
  result = boo_render_state_row_iterator_new(NULL, &row_iter);
  assert(result == BOO_SUCCESS);

  result = boo_render_state_get(
      render_state, BOO_RENDER_STATE_DATA_ROW_ITERATOR, &row_iter);
  assert(result == BOO_SUCCESS);

  BooRenderStateRowCells cells = NULL;
  result = boo_render_state_row_cells_new(NULL, &cells);
  assert(result == BOO_SUCCESS);

  uint16_t row_y = 0;
  while (boo_render_state_row_iterator_next_dirty(row_iter, &row_y)) {
    printf("Row %2u [dirty]: ", row_y);

    // Query the row-local selection range. Rows without a selection return
    // BOO_NO_VALUE; selected rows return inclusive start/end columns.
    BooRenderStateRowSelection row_selection =
        BOO_INIT_SIZED(BooRenderStateRowSelection);
    result = boo_render_state_row_get(
        row_iter, BOO_RENDER_STATE_ROW_DATA_SELECTION, &row_selection);
    assert(result == BOO_SUCCESS || result == BOO_NO_VALUE);
    if (result == BOO_SUCCESS) {
      printf("selection=%u..%u ",
             row_selection.start_x, row_selection.end_x);
    }

    // Get cells for this row (reuses the same cells handle).
    result = boo_render_state_row_get(
        row_iter, BOO_RENDER_STATE_ROW_DATA_CELLS, &cells);
    assert(result == BOO_SUCCESS);

    while (boo_render_state_row_cells_next(cells)) {
      // Get the grapheme length; 0 means the cell is empty.
      uint32_t grapheme_len = 0;
      boo_render_state_row_cells_get(
          cells, BOO_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN,
          &grapheme_len);

      if (grapheme_len == 0) {
        putchar(' ');
        continue;
      }

      // Read the style for this cell. Returns the default style for
      // cells that have no explicit styling.
      BooStyle style = BOO_INIT_SIZED(BooStyle);
      boo_render_state_row_cells_get(
          cells, BOO_RENDER_STATE_ROW_CELLS_DATA_STYLE, &style);

      // Resolve foreground color for this cell.
      BooColorRgb fg =
          resolve_color(style.fg_color, &colors, colors.foreground);

      // Emit ANSI true-color escape for the foreground.
      printf("\033[38;2;%u;%u;%um", fg.r, fg.g, fg.b);
      if (style.bold) printf("\033[1m");
      if (style.underline) printf("\033[4m");

      // Read grapheme codepoints into a buffer and print them.
      // The buffer must be at least grapheme_len elements.
      uint32_t codepoints[16];
      uint32_t len = grapheme_len < 16 ? grapheme_len : 16;
      boo_render_state_row_cells_get(
          cells, BOO_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_BUF,
          codepoints);

      for (uint32_t i = 0; i < len; i++) {
        // Simple ASCII print; a real renderer would handle UTF-8.
        if (codepoints[i] < 128)
          putchar((char)codepoints[i]);
        else
          printf("U+%04X", codepoints[i]);
      }

      printf("\033[0m");  // Reset style after each cell.
    }

    printf("\n");
  }
  //! [render-row-iterate]

  //! [render-dirty-reset]
  // After successfully rendering the complete frame, clear both the global
  // and per-row dirty state in one call.
  result = boo_render_state_clean(render_state);
  assert(result == BOO_SUCCESS);
  //! [render-dirty-reset]

  // Cleanup
  boo_render_state_row_cells_free(cells);
  boo_render_state_row_iterator_free(row_iter);
  boo_render_state_free(render_state);
  boo_terminal_free(terminal);
  return 0;
}
