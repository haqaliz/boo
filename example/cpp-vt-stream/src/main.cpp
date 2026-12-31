#include <cassert>
#include <cstdio>
#include <cstring>
#include <boo/vt.h>

int main() {
  // Create a terminal
  BooTerminal terminal;
  BooResult result = boo_terminal_new(nullptr, &terminal, 80, 24);
  assert(result == BOO_SUCCESS);

  // Feed VT data into the terminal
  const char *text = "Hello from C++!\r\n";
  boo_terminal_vt_write(terminal, reinterpret_cast<const uint8_t *>(text), std::strlen(text));

  text = "\x1b[1;32mGreen Text\x1b[0m\r\n";
  boo_terminal_vt_write(terminal, reinterpret_cast<const uint8_t *>(text), std::strlen(text));

  text = "\x1b[1;1HTop-left corner\r\n";
  boo_terminal_vt_write(terminal, reinterpret_cast<const uint8_t *>(text), std::strlen(text));

  // Get the final terminal state as a plain string
  BooFormatterTerminalOptions fmt_opts =
      BOO_INIT_SIZED(BooFormatterTerminalOptions);
  fmt_opts.emit = BOO_FORMATTER_FORMAT_PLAIN;
  fmt_opts.trim = true;

  BooFormatter formatter;
  result = boo_formatter_terminal_new(nullptr, &formatter, terminal, fmt_opts);
  assert(result == BOO_SUCCESS);

  uint8_t *buf = nullptr;
  size_t len = 0;
  result = boo_formatter_format_alloc(formatter, nullptr, &buf, &len);
  assert(result == BOO_SUCCESS);

  std::fwrite(buf, 1, len, stdout);
  std::printf("\n");

  boo_free(nullptr, buf, len);
  boo_formatter_free(formatter);
  boo_terminal_free(terminal);
  return 0;
}
