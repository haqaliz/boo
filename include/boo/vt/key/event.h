/**
 * @file event.h
 *
 * Key event representation and manipulation.
 */

#ifndef BOO_VT_KEY_EVENT_H
#define BOO_VT_KEY_EVENT_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <boo/vt/types.h>
#include <boo/vt/allocator.h>

/**
 * Opaque handle to a key event.
 * 
 * This handle represents a keyboard input event containing information about
 * the physical key pressed, modifiers, and generated text.
 *
 * @ingroup key
 */
typedef struct BooKeyEventImpl *BooKeyEvent;

/**
 * Keyboard input event types.
 *
 * @ingroup key
 */
typedef enum BOO_ENUM_TYPED {
    /** Key was released */
    BOO_KEY_ACTION_RELEASE = 0,
    /** Key was pressed */
    BOO_KEY_ACTION_PRESS = 1,
    /** Key is being repeated (held down) */
    BOO_KEY_ACTION_REPEAT = 2,
    BOO_KEY_ACTION_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooKeyAction;

/**
 * Keyboard modifier keys bitmask.
 *
 * A bitmask representing all keyboard modifiers. This tracks which modifier keys 
 * are pressed and, where supported by the platform, which side (left or right) 
 * of each modifier is active.
 *
 * Use the BOO_MODS_* constants to test and set individual modifiers.
 *
 * Modifier side bits are only meaningful when the corresponding modifier bit is set.
 * Not all platforms support distinguishing between left and right modifier 
 * keys and Boo is built to expect that some platforms may not provide this
 * information.
 *
 * @ingroup key
 */
typedef uint16_t BooMods;

/** Shift key is pressed */
#define BOO_MODS_SHIFT (1 << 0)
/** Control key is pressed */
#define BOO_MODS_CTRL (1 << 1)
/** Alt/Option key is pressed */
#define BOO_MODS_ALT (1 << 2)
/** Super/Command/Windows key is pressed */
#define BOO_MODS_SUPER (1 << 3)
/** Caps Lock is active */
#define BOO_MODS_CAPS_LOCK (1 << 4)
/** Num Lock is active */
#define BOO_MODS_NUM_LOCK (1 << 5)

/**
 * Right shift is pressed (0 = left, 1 = right).
 * Only meaningful when BOO_MODS_SHIFT is set.
 */
#define BOO_MODS_SHIFT_SIDE (1 << 6)
/**
 * Right ctrl is pressed (0 = left, 1 = right).
 * Only meaningful when BOO_MODS_CTRL is set.
 */
#define BOO_MODS_CTRL_SIDE (1 << 7)
/**
 * Right alt is pressed (0 = left, 1 = right).
 * Only meaningful when BOO_MODS_ALT is set.
 */
#define BOO_MODS_ALT_SIDE (1 << 8)
/**
 * Right super is pressed (0 = left, 1 = right).
 * Only meaningful when BOO_MODS_SUPER is set.
 */
#define BOO_MODS_SUPER_SIDE (1 << 9)

/**
 * Physical key codes.
 *
 * The set of key codes that Boo is aware of. These represent physical keys 
 * on the keyboard and are layout-independent. For example, the "a" key on a US 
 * keyboard is the same as the "ф" key on a Russian keyboard, but both will 
 * report the same key_a value.
 *
 * Layout-dependent strings are provided separately as UTF-8 text and are produced 
 * by the platform. These values are based on the W3C UI Events KeyboardEvent code 
 * standard. See: https://www.w3.org/TR/uievents-code
 *
 * @ingroup key
 */
typedef enum BOO_ENUM_TYPED {
    BOO_KEY_UNIDENTIFIED = 0,

    // Writing System Keys (W3C § 3.1.1)
    BOO_KEY_BACKQUOTE,
    BOO_KEY_BACKSLASH,
    BOO_KEY_BRACKET_LEFT,
    BOO_KEY_BRACKET_RIGHT,
    BOO_KEY_COMMA,
    BOO_KEY_DIGIT_0,
    BOO_KEY_DIGIT_1,
    BOO_KEY_DIGIT_2,
    BOO_KEY_DIGIT_3,
    BOO_KEY_DIGIT_4,
    BOO_KEY_DIGIT_5,
    BOO_KEY_DIGIT_6,
    BOO_KEY_DIGIT_7,
    BOO_KEY_DIGIT_8,
    BOO_KEY_DIGIT_9,
    BOO_KEY_EQUAL,
    BOO_KEY_INTL_BACKSLASH,
    BOO_KEY_INTL_RO,
    BOO_KEY_INTL_YEN,
    BOO_KEY_A,
    BOO_KEY_B,
    BOO_KEY_C,
    BOO_KEY_D,
    BOO_KEY_E,
    BOO_KEY_F,
    BOO_KEY_G,
    BOO_KEY_H,
    BOO_KEY_I,
    BOO_KEY_J,
    BOO_KEY_K,
    BOO_KEY_L,
    BOO_KEY_M,
    BOO_KEY_N,
    BOO_KEY_O,
    BOO_KEY_P,
    BOO_KEY_Q,
    BOO_KEY_R,
    BOO_KEY_S,
    BOO_KEY_T,
    BOO_KEY_U,
    BOO_KEY_V,
    BOO_KEY_W,
    BOO_KEY_X,
    BOO_KEY_Y,
    BOO_KEY_Z,
    BOO_KEY_MINUS,
    BOO_KEY_PERIOD,
    BOO_KEY_QUOTE,
    BOO_KEY_SEMICOLON,
    BOO_KEY_SLASH,

    // Functional Keys (W3C § 3.1.2)
    BOO_KEY_ALT_LEFT,
    BOO_KEY_ALT_RIGHT,
    BOO_KEY_BACKSPACE,
    BOO_KEY_CAPS_LOCK,
    BOO_KEY_CONTEXT_MENU,
    BOO_KEY_CONTROL_LEFT,
    BOO_KEY_CONTROL_RIGHT,
    BOO_KEY_ENTER,
    BOO_KEY_META_LEFT,
    BOO_KEY_META_RIGHT,
    BOO_KEY_SHIFT_LEFT,
    BOO_KEY_SHIFT_RIGHT,
    BOO_KEY_SPACE,
    BOO_KEY_TAB,
    BOO_KEY_CONVERT,
    BOO_KEY_KANA_MODE,
    BOO_KEY_NON_CONVERT,

    // Control Pad Section (W3C § 3.2)
    BOO_KEY_DELETE,
    BOO_KEY_END,
    BOO_KEY_HELP,
    BOO_KEY_HOME,
    BOO_KEY_INSERT,
    BOO_KEY_PAGE_DOWN,
    BOO_KEY_PAGE_UP,

    // Arrow Pad Section (W3C § 3.3)
    BOO_KEY_ARROW_DOWN,
    BOO_KEY_ARROW_LEFT,
    BOO_KEY_ARROW_RIGHT,
    BOO_KEY_ARROW_UP,

    // Numpad Section (W3C § 3.4)
    BOO_KEY_NUM_LOCK,
    BOO_KEY_NUMPAD_0,
    BOO_KEY_NUMPAD_1,
    BOO_KEY_NUMPAD_2,
    BOO_KEY_NUMPAD_3,
    BOO_KEY_NUMPAD_4,
    BOO_KEY_NUMPAD_5,
    BOO_KEY_NUMPAD_6,
    BOO_KEY_NUMPAD_7,
    BOO_KEY_NUMPAD_8,
    BOO_KEY_NUMPAD_9,
    BOO_KEY_NUMPAD_ADD,
    BOO_KEY_NUMPAD_BACKSPACE,
    BOO_KEY_NUMPAD_CLEAR,
    BOO_KEY_NUMPAD_CLEAR_ENTRY,
    BOO_KEY_NUMPAD_COMMA,
    BOO_KEY_NUMPAD_DECIMAL,
    BOO_KEY_NUMPAD_DIVIDE,
    BOO_KEY_NUMPAD_ENTER,
    BOO_KEY_NUMPAD_EQUAL,
    BOO_KEY_NUMPAD_MEMORY_ADD,
    BOO_KEY_NUMPAD_MEMORY_CLEAR,
    BOO_KEY_NUMPAD_MEMORY_RECALL,
    BOO_KEY_NUMPAD_MEMORY_STORE,
    BOO_KEY_NUMPAD_MEMORY_SUBTRACT,
    BOO_KEY_NUMPAD_MULTIPLY,
    BOO_KEY_NUMPAD_PAREN_LEFT,
    BOO_KEY_NUMPAD_PAREN_RIGHT,
    BOO_KEY_NUMPAD_SUBTRACT,
    BOO_KEY_NUMPAD_SEPARATOR,
    BOO_KEY_NUMPAD_UP,
    BOO_KEY_NUMPAD_DOWN,
    BOO_KEY_NUMPAD_RIGHT,
    BOO_KEY_NUMPAD_LEFT,
    BOO_KEY_NUMPAD_BEGIN,
    BOO_KEY_NUMPAD_HOME,
    BOO_KEY_NUMPAD_END,
    BOO_KEY_NUMPAD_INSERT,
    BOO_KEY_NUMPAD_DELETE,
    BOO_KEY_NUMPAD_PAGE_UP,
    BOO_KEY_NUMPAD_PAGE_DOWN,

    // Function Section (W3C § 3.5)
    BOO_KEY_ESCAPE,
    BOO_KEY_F1,
    BOO_KEY_F2,
    BOO_KEY_F3,
    BOO_KEY_F4,
    BOO_KEY_F5,
    BOO_KEY_F6,
    BOO_KEY_F7,
    BOO_KEY_F8,
    BOO_KEY_F9,
    BOO_KEY_F10,
    BOO_KEY_F11,
    BOO_KEY_F12,
    BOO_KEY_F13,
    BOO_KEY_F14,
    BOO_KEY_F15,
    BOO_KEY_F16,
    BOO_KEY_F17,
    BOO_KEY_F18,
    BOO_KEY_F19,
    BOO_KEY_F20,
    BOO_KEY_F21,
    BOO_KEY_F22,
    BOO_KEY_F23,
    BOO_KEY_F24,
    BOO_KEY_F25,
    BOO_KEY_FN,
    BOO_KEY_FN_LOCK,
    BOO_KEY_PRINT_SCREEN,
    BOO_KEY_SCROLL_LOCK,
    BOO_KEY_PAUSE,

    // Media Keys (W3C § 3.6)
    BOO_KEY_BROWSER_BACK,
    BOO_KEY_BROWSER_FAVORITES,
    BOO_KEY_BROWSER_FORWARD,
    BOO_KEY_BROWSER_HOME,
    BOO_KEY_BROWSER_REFRESH,
    BOO_KEY_BROWSER_SEARCH,
    BOO_KEY_BROWSER_STOP,
    BOO_KEY_EJECT,
    BOO_KEY_LAUNCH_APP_1,
    BOO_KEY_LAUNCH_APP_2,
    BOO_KEY_LAUNCH_MAIL,
    BOO_KEY_MEDIA_PLAY_PAUSE,
    BOO_KEY_MEDIA_SELECT,
    BOO_KEY_MEDIA_STOP,
    BOO_KEY_MEDIA_TRACK_NEXT,
    BOO_KEY_MEDIA_TRACK_PREVIOUS,
    BOO_KEY_POWER,
    BOO_KEY_SLEEP,
    BOO_KEY_AUDIO_VOLUME_DOWN,
    BOO_KEY_AUDIO_VOLUME_MUTE,
    BOO_KEY_AUDIO_VOLUME_UP,
    BOO_KEY_WAKE_UP,

    // Legacy, Non-standard, and Special Keys (W3C § 3.7)
    BOO_KEY_COPY,
    BOO_KEY_CUT,
    BOO_KEY_PASTE,
    BOO_KEY_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooKey;

/**
 * Create a new key event instance.
 * 
 * Creates a new key event with default values. The event must be freed using
 * boo_key_event_free() when no longer needed.
 * 
 * @param allocator Pointer to the allocator to use for memory management, or NULL to use the default allocator
 * @param event Pointer to store the created key event handle
 * @return BOO_SUCCESS on success, or an error code on failure
 * 
 * @ingroup key
 */
BOO_API BooResult boo_key_event_new(const BooAllocator *allocator, BooKeyEvent *event);

/**
 * Free a key event instance.
 * 
 * Releases all resources associated with the key event. After this call,
 * the event handle becomes invalid and must not be used.
 * 
 * @param event The key event handle to free (may be NULL)
 * 
 * @ingroup key
 */
BOO_API void boo_key_event_free(BooKeyEvent event);

/**
 * Set the key action (press, release, repeat).
 *
 * @param event The key event handle, must not be NULL
 * @param action The action to set
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_action(BooKeyEvent event, BooKeyAction action);

/**
 * Get the key action (press, release, repeat).
 *
 * @param event The key event handle, must not be NULL
 * @return The key action
 *
 * @ingroup key
 */
BOO_API BooKeyAction boo_key_event_get_action(BooKeyEvent event);

/**
 * Set the physical key code.
 *
 * @param event The key event handle, must not be NULL
 * @param key The physical key code to set
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_key(BooKeyEvent event, BooKey key);

/**
 * Get the physical key code.
 *
 * @param event The key event handle, must not be NULL
 * @return The physical key code
 *
 * @ingroup key
 */
BOO_API BooKey boo_key_event_get_key(BooKeyEvent event);

/**
 * Set the modifier keys bitmask.
 *
 * @param event The key event handle, must not be NULL
 * @param mods The modifier keys bitmask to set
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_mods(BooKeyEvent event, BooMods mods);

/**
 * Get the modifier keys bitmask.
 *
 * @param event The key event handle, must not be NULL
 * @return The modifier keys bitmask
 *
 * @ingroup key
 */
BOO_API BooMods boo_key_event_get_mods(BooKeyEvent event);

/**
 * Set the consumed modifiers bitmask.
 *
 * @param event The key event handle, must not be NULL
 * @param consumed_mods The consumed modifiers bitmask to set
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_consumed_mods(BooKeyEvent event, BooMods consumed_mods);

/**
 * Get the consumed modifiers bitmask.
 *
 * @param event The key event handle, must not be NULL
 * @return The consumed modifiers bitmask
 *
 * @ingroup key
 */
BOO_API BooMods boo_key_event_get_consumed_mods(BooKeyEvent event);

/**
 * Set whether the key event is part of a composition sequence.
 *
 * @param event The key event handle, must not be NULL
 * @param composing Whether the key event is part of a composition sequence
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_composing(BooKeyEvent event, bool composing);

/**
 * Get whether the key event is part of a composition sequence.
 *
 * @param event The key event handle, must not be NULL
 * @return Whether the key event is part of a composition sequence
 *
 * @ingroup key
 */
BOO_API bool boo_key_event_get_composing(BooKeyEvent event);

/**
 * Set the UTF-8 text generated by the key for the current keyboard layout.
 *
 * Must contain the unmodified character before any Ctrl/Meta transformations.
 * The encoder derives modifier sequences from the logical key and mods
 * bitmask, not from this text. Do not pass C0 control characters
 * (U+0000-U+001F, U+007F) or platform function key codes (e.g. macOS PUA
 * U+F700-U+F8FF); pass NULL instead and let the encoder use the logical key.
 *
 * The key event does NOT take ownership of the text pointer. The caller
 * must ensure the string remains valid for the lifetime needed by the event.
 *
 * @param event The key event handle, must not be NULL
 * @param utf8 The UTF-8 text to set (or NULL for empty)
 * @param len Length of the UTF-8 text in bytes
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_utf8(BooKeyEvent event, const char *utf8, size_t len);

/**
 * Get the UTF-8 text generated by the key event.
 *
 * The returned pointer is valid until the event is freed or the UTF-8 text is modified.
 *
 * @param event The key event handle, must not be NULL
 * @param len Pointer to store the length of the UTF-8 text in bytes (may be NULL)
 * @return The UTF-8 text (or NULL for empty)
 *
 * @ingroup key
 */
BOO_API const char *boo_key_event_get_utf8(BooKeyEvent event, size_t *len);

/**
 * Set the unshifted Unicode codepoint.
 *
 * @param event The key event handle, must not be NULL
 * @param codepoint The unshifted Unicode codepoint to set
 *
 * @ingroup key
 */
BOO_API void boo_key_event_set_unshifted_codepoint(BooKeyEvent event, uint32_t codepoint);

/**
 * Get the unshifted Unicode codepoint.
 *
 * @param event The key event handle, must not be NULL
 * @return The unshifted Unicode codepoint
 *
 * @ingroup key
 */
BOO_API uint32_t boo_key_event_get_unshifted_codepoint(BooKeyEvent event);

#endif /* BOO_VT_KEY_EVENT_H */
