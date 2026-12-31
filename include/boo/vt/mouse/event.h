/**
 * @file event.h
 *
 * Mouse event representation and manipulation.
 */

#ifndef BOO_VT_MOUSE_EVENT_H
#define BOO_VT_MOUSE_EVENT_H

#include <stdbool.h>
#include <boo/vt/allocator.h>
#include <boo/vt/key/event.h>
#include <boo/vt/types.h>

/**
 * Opaque handle to a mouse event.
 *
 * This handle represents a normalized mouse input event containing
 * action, button, modifiers, and surface-space position.
 *
 * @ingroup mouse
 */
typedef struct BooMouseEventImpl *BooMouseEvent;

/**
 * Mouse event action type.
 *
 * @ingroup mouse
 */
typedef enum BOO_ENUM_TYPED {
  /** Mouse button was pressed. */
  BOO_MOUSE_ACTION_PRESS = 0,

  /** Mouse button was released. */
  BOO_MOUSE_ACTION_RELEASE = 1,

  /** Mouse moved. */
  BOO_MOUSE_ACTION_MOTION = 2,
  BOO_MOUSE_ACTION_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooMouseAction;

/**
 * Mouse button identity.
 *
 * @ingroup mouse
 */
typedef enum BOO_ENUM_TYPED {
  BOO_MOUSE_BUTTON_UNKNOWN = 0,
  BOO_MOUSE_BUTTON_LEFT = 1,
  BOO_MOUSE_BUTTON_RIGHT = 2,
  BOO_MOUSE_BUTTON_MIDDLE = 3,
  BOO_MOUSE_BUTTON_FOUR = 4,
  BOO_MOUSE_BUTTON_FIVE = 5,
  BOO_MOUSE_BUTTON_SIX = 6,
  BOO_MOUSE_BUTTON_SEVEN = 7,
  BOO_MOUSE_BUTTON_EIGHT = 8,
  BOO_MOUSE_BUTTON_NINE = 9,
  BOO_MOUSE_BUTTON_TEN = 10,
  BOO_MOUSE_BUTTON_ELEVEN = 11,
  BOO_MOUSE_BUTTON_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooMouseButton;

/**
 * Mouse position in surface-space pixels.
 *
 * @ingroup mouse
 */
typedef struct {
  float x;
  float y;
} BooMousePosition;

/**
 * Create a new mouse event instance.
 *
 * @param allocator Pointer to allocator, or NULL to use the default allocator
 * @param event Pointer to store the created event handle
 * @return BOO_SUCCESS on success, or an error code on failure
 *
 * @ingroup mouse
 */
BOO_API BooResult boo_mouse_event_new(const BooAllocator *allocator,
                                      BooMouseEvent *event);

/**
 * Free a mouse event instance.
 *
 * @param event The mouse event handle to free (may be NULL)
 *
 * @ingroup mouse
 */
BOO_API void boo_mouse_event_free(BooMouseEvent event);

/**
 * Set the event action.
 *
 * @param event The event handle, must not be NULL
 * @param action The action to set
 *
 * @ingroup mouse
 */
BOO_API void boo_mouse_event_set_action(BooMouseEvent event,
                                    BooMouseAction action);

/**
 * Get the event action.
 *
 * @param event The event handle, must not be NULL
 * @return The event action
 *
 * @ingroup mouse
 */
BOO_API BooMouseAction boo_mouse_event_get_action(BooMouseEvent event);

/**
 * Set the event button.
 *
 * This sets a concrete button identity for the event.
 * To represent "no button" (for motion events), use
 * boo_mouse_event_clear_button().
 *
 * @param event The event handle, must not be NULL
 * @param button The button to set
 *
 * @ingroup mouse
 */
BOO_API void boo_mouse_event_set_button(BooMouseEvent event,
                                    BooMouseButton button);

/**
 * Clear the event button.
 *
 * This sets the event button to "none".
 *
 * @param event The event handle, must not be NULL
 *
 * @ingroup mouse
 */
BOO_API void boo_mouse_event_clear_button(BooMouseEvent event);

/**
 * Get the event button.
 *
 * @param event The event handle, must not be NULL
 * @param out_button Output pointer for the button value (may be NULL)
 * @return true if a button is set, false if no button is set
 *
 * @ingroup mouse
 */
BOO_API bool boo_mouse_event_get_button(BooMouseEvent event,
                                    BooMouseButton *out_button);

/**
 * Set keyboard modifiers held during the event.
 *
 * @param event The event handle, must not be NULL
 * @param mods Modifier bitmask
 *
 * @ingroup mouse
 */
BOO_API void boo_mouse_event_set_mods(BooMouseEvent event,
                                  BooMods mods);

/**
 * Get keyboard modifiers held during the event.
 *
 * @param event The event handle, must not be NULL
 * @return Modifier bitmask
 *
 * @ingroup mouse
 */
BOO_API BooMods boo_mouse_event_get_mods(BooMouseEvent event);

/**
 * Set the event position in surface-space pixels.
 *
 * @param event The event handle, must not be NULL
 * @param position The position to set
 *
 * @ingroup mouse
 */
BOO_API void boo_mouse_event_set_position(BooMouseEvent event,
                                      BooMousePosition position);

/**
 * Get the event position in surface-space pixels.
 *
 * @param event The event handle, must not be NULL
 * @return The current event position
 *
 * @ingroup mouse
 */
BOO_API BooMousePosition boo_mouse_event_get_position(BooMouseEvent event);

#endif /* BOO_VT_MOUSE_EVENT_H */
