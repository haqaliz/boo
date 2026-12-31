/**
 * @file mouse.h
 *
 * Mouse support module - encode mouse events and provide pointer shapes.
 */

#ifndef BOO_VT_MOUSE_H
#define BOO_VT_MOUSE_H

/** @defgroup mouse Mouse Support
 *
 * Utilities for encoding mouse events into terminal escape sequences,
 * supporting X10, UTF-8, SGR, URxvt, and SGR-Pixels mouse protocols.
 *
 * ## Basic Usage
 *
 * 1. Create an encoder instance with boo_mouse_encoder_new().
 * 2. Configure encoder options with boo_mouse_encoder_setopt() or
 *    boo_mouse_encoder_setopt_from_terminal().
 * 3. For each mouse event:
 *    - Create a mouse event with boo_mouse_event_new().
 *    - Set event properties (action, button, modifiers, position).
 *    - Encode with boo_mouse_encoder_encode().
 *    - Free the event with boo_mouse_event_free() or reuse it.
 * 4. Free the encoder with boo_mouse_encoder_free() when done.
 *
 * For a complete working example, see example/c-vt-encode-mouse in the
 * repository.
 *
 * ## Example
 *
 * @snippet c-vt-encode-mouse/src/main.c mouse-encode
 *
 * ## Example: Encoding with Terminal State
 *
 * When you have a BooTerminal, you can sync its tracking mode and
 * output format into the encoder automatically:
 *
 * @code{.c}
 * // Create a terminal and feed it some VT data that enables mouse tracking
 * BooTerminal terminal;
 * boo_terminal_new(NULL, &terminal, 80, 24);
 *
 * // Application might write data that enables mouse reporting, etc.
 * boo_terminal_vt_write(terminal, vt_data, vt_len);
 *
 * // Create an encoder and sync its options from the terminal
 * BooMouseEncoder encoder;
 * boo_mouse_encoder_new(NULL, &encoder);
 * boo_mouse_encoder_setopt_from_terminal(encoder, terminal);
 *
 * // Encode a mouse event using the terminal-derived options
 * char buf[128];
 * size_t written = 0;
 * boo_mouse_encoder_encode(encoder, event, buf, sizeof(buf), &written);
 *
 * boo_mouse_encoder_free(encoder);
 * boo_terminal_free(terminal);
 * @endcode
 *
 * @{
 */

#include <boo/vt/types.h>
#include <boo/vt/mouse/event.h>
#include <boo/vt/mouse/encoder.h>

/**
 * Mouse pointer shapes based on the W3C cursor names.
 *
 * Hosts map these values to their native pointer shapes; not every platform
 * supports every shape. These are pointer shapes, not terminal text cursors.
 *
 * @ingroup mouse
 */
typedef enum BOO_ENUM_TYPED {
  BOO_MOUSE_SHAPE_DEFAULT = 0,
  BOO_MOUSE_SHAPE_CONTEXT_MENU = 1,
  BOO_MOUSE_SHAPE_HELP = 2,
  BOO_MOUSE_SHAPE_POINTER = 3,
  BOO_MOUSE_SHAPE_PROGRESS = 4,
  BOO_MOUSE_SHAPE_WAIT = 5,
  BOO_MOUSE_SHAPE_CELL = 6,
  BOO_MOUSE_SHAPE_CROSSHAIR = 7,
  BOO_MOUSE_SHAPE_TEXT = 8,
  BOO_MOUSE_SHAPE_VERTICAL_TEXT = 9,
  BOO_MOUSE_SHAPE_ALIAS = 10,
  BOO_MOUSE_SHAPE_COPY = 11,
  BOO_MOUSE_SHAPE_MOVE = 12,
  BOO_MOUSE_SHAPE_NO_DROP = 13,
  BOO_MOUSE_SHAPE_NOT_ALLOWED = 14,
  BOO_MOUSE_SHAPE_GRAB = 15,
  BOO_MOUSE_SHAPE_GRABBING = 16,
  BOO_MOUSE_SHAPE_ALL_SCROLL = 17,
  BOO_MOUSE_SHAPE_COL_RESIZE = 18,
  BOO_MOUSE_SHAPE_ROW_RESIZE = 19,
  BOO_MOUSE_SHAPE_N_RESIZE = 20,
  BOO_MOUSE_SHAPE_E_RESIZE = 21,
  BOO_MOUSE_SHAPE_S_RESIZE = 22,
  BOO_MOUSE_SHAPE_W_RESIZE = 23,
  BOO_MOUSE_SHAPE_NE_RESIZE = 24,
  BOO_MOUSE_SHAPE_NW_RESIZE = 25,
  BOO_MOUSE_SHAPE_SE_RESIZE = 26,
  BOO_MOUSE_SHAPE_SW_RESIZE = 27,
  BOO_MOUSE_SHAPE_EW_RESIZE = 28,
  BOO_MOUSE_SHAPE_NS_RESIZE = 29,
  BOO_MOUSE_SHAPE_NESW_RESIZE = 30,
  BOO_MOUSE_SHAPE_NWSE_RESIZE = 31,
  BOO_MOUSE_SHAPE_ZOOM_IN = 32,
  BOO_MOUSE_SHAPE_ZOOM_OUT = 33,
  BOO_MOUSE_SHAPE_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooMouseShape;

/** @} */

#endif /* BOO_VT_MOUSE_H */
