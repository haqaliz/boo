#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

int main(void) {
  //! [vt-stream-init]
  // Create a terminal
  BooTerminal terminal;
  BooResult result = boo_terminal_new(NULL, &terminal, 80, 24);
  assert(result == BOO_SUCCESS);
  //! [vt-stream-init]

  //! [vt-stream-write]
  // Feed VT data into the terminal
  const char *text = "Hello, World!\r\n";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));

  // ANSI color codes: ESC[1;32m = bold green, ESC[0m = reset
  text = "\x1b[1;32mGreen Text\x1b[0m\r\n";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));

  // Cursor positioning: ESC[1;1H = move to row 1, column 1
  text = "\x1b[1;1HTop-left corner\r\n";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));

  // Cursor movement: ESC[5B = move down 5 lines
  text = "\x1b[5B";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));
  text = "Moved down!\r\n";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));

  // Erase line: ESC[2K = clear entire line
  text = "\x1b[2K";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));
  text = "New content\r\n";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));

  // Multiple lines
  text = "Line A\r\nLine B\r\nLine C\r\n";
  boo_terminal_vt_write(terminal, (const uint8_t *)text, strlen(text));
  //! [vt-stream-write]

  //! [vt-stream-read]
  // Get the final terminal state as a plain string using the formatter
  BooFormatterTerminalOptions fmt_opts =
      BOO_INIT_SIZED(BooFormatterTerminalOptions);
  fmt_opts.emit = BOO_FORMATTER_FORMAT_PLAIN;
  fmt_opts.trim = true;

  BooFormatter formatter;
  result = boo_formatter_terminal_new(NULL, &formatter, terminal, fmt_opts);
  assert(result == BOO_SUCCESS);

  uint8_t *buf = NULL;
  size_t len = 0;
  result = boo_formatter_format_alloc(formatter, NULL, &buf, &len);
  assert(result == BOO_SUCCESS);

  fwrite(buf, 1, len, stdout);
  printf("\n");

  boo_free(NULL, buf, len);
  boo_formatter_free(formatter);
  //! [vt-stream-read]

  boo_terminal_free(terminal);
  return 0;
}
