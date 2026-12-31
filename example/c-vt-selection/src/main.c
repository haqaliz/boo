#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

//! [selection-main]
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
  BooFormatterTerminalOptions opts = BOO_INIT_SIZED(BooFormatterTerminalOptions);
  opts.emit = BOO_FORMATTER_FORMAT_PLAIN;
  opts.trim = true;
  opts.selection = selection;

  BooFormatter formatter;
  BooResult result = boo_formatter_terminal_new(
      NULL, &formatter, terminal, opts);
  assert(result == BOO_SUCCESS);

  uint8_t *buf = NULL;
  size_t len = 0;
  result = boo_formatter_format_alloc(formatter, NULL, &buf, &len);
  assert(result == BOO_SUCCESS);

  printf("%s: ", label);
  fwrite(buf, 1, len, stdout);
  printf("\n");

  boo_free(NULL, buf, len);
  boo_formatter_free(formatter);
}

int main() {
  BooTerminal terminal;
  BooResult result = boo_terminal_new(NULL, &terminal, 80, 8);
  assert(result == BOO_SUCCESS);

  // A realistic shell transcript with OSC 133 semantic prompt markers.
  // Boo uses these markers to distinguish prompt/input from command
  // output for semantic line and output selections.
  vt_write(terminal,
      "\033]133;A\007$ "           // Prompt starts: "$ "
      "\033]133;B\007git status"  // Input starts: "git status"
      "\033]133;C\007\r\n"        // Output starts after Enter
      "On branch main\r\n"
      "nothing to commit, working tree clean");

  BooSelection selection = BOO_INIT_SIZED(BooSelection);

  // Double-click style word selection under the cursor.
  BooTerminalSelectWordOptions word = BOO_INIT_SIZED(BooTerminalSelectWordOptions);
  word.ref = ref_at(terminal, 6, 0); // the "status" in "git status"
  result = boo_terminal_select_word(terminal, &word, &selection);
  assert(result == BOO_SUCCESS);
  print_selection(terminal, "word", &selection);

  //! [selection-word-between]
  // Double-click-and-drag style selection. Suppose the user double-clicks
  // "git" and drags to "status". The pointer may pass over whitespace, so
  // select the nearest word between the original click and current drag point
  // in both directions, then combine the outer word bounds.
  BooGridRef click_ref = ref_at(terminal, 2, 0); // the "git" in "git status"
  BooGridRef drag_ref = ref_at(terminal, 6, 0);  // the "status" in "git status"

  BooTerminalSelectWordBetweenOptions start_word_opts =
      BOO_INIT_SIZED(BooTerminalSelectWordBetweenOptions);
  start_word_opts.start = click_ref;
  start_word_opts.end = drag_ref;

  BooSelection start_word = BOO_INIT_SIZED(BooSelection);
  result = boo_terminal_select_word_between(
      terminal, &start_word_opts, &start_word);
  assert(result == BOO_SUCCESS);

  BooTerminalSelectWordBetweenOptions end_word_opts =
      BOO_INIT_SIZED(BooTerminalSelectWordBetweenOptions);
  end_word_opts.start = drag_ref;
  end_word_opts.end = click_ref;

  BooSelection end_word = BOO_INIT_SIZED(BooSelection);
  result = boo_terminal_select_word_between(
      terminal, &end_word_opts, &end_word);
  assert(result == BOO_SUCCESS);

  BooSelection drag_selection = BOO_INIT_SIZED(BooSelection);
  drag_selection.start = start_word.start;
  drag_selection.end = end_word.end;
  print_selection(terminal, "double-click drag", &drag_selection);
  //! [selection-word-between]

  // Triple-click style line selection. With semantic prompt boundaries enabled,
  // this selects only the input area rather than the leading "$ " prompt.
  BooTerminalSelectLineOptions line = BOO_INIT_SIZED(BooTerminalSelectLineOptions);
  line.ref = ref_at(terminal, 2, 0); // the "git status" input area
  line.semantic_prompt_boundary = true;
  result = boo_terminal_select_line(terminal, &line, &selection);
  assert(result == BOO_SUCCESS);
  print_selection(terminal, "line", &selection);

  // Select exactly the command output for the command under the cursor.
  result = boo_terminal_select_output(
      terminal, ref_at(terminal, 0, 1), &selection);
  assert(result == BOO_SUCCESS);
  print_selection(terminal, "output", &selection);

  // Select all visible content.
  result = boo_terminal_select_all(terminal, &selection);
  assert(result == BOO_SUCCESS);
  print_selection(terminal, "all", &selection);

  boo_terminal_free(terminal);
  return 0;
}
//! [selection-main]
