#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <boo/vt.h>

int main() {
  BooOscParser parser;
  if (boo_osc_new(NULL, &parser) != BOO_SUCCESS) {
    return 1;
  }
  
  // Setup change window title command to change the title to "hello"
  boo_osc_next(parser, '0');
  boo_osc_next(parser, ';');
  const char *title = "hello";
  for (size_t i = 0; i < strlen(title); i++) {
    boo_osc_next(parser, title[i]);
  }
  
  // End parsing and get command
  BooOscCommand command = boo_osc_end(parser, 0);
  
  // Get and print command type
  BooOscCommandType type = boo_osc_command_type(command);
  printf("Command type: %d\n", type);
  
  // Extract and print the title
  if (boo_osc_command_data(command, BOO_OSC_DATA_CHANGE_WINDOW_TITLE_STR, &title)) {
    printf("Extracted title: %s\n", title);
  } else {
    printf("Failed to extract title\n");
  }
  
  boo_osc_free(parser);
  return 0;
}
