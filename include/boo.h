// Boo's internal embedder API, a.k.a. "libboo-internal".
//
// The only consumer of this API is the macOS app, and while it is fairly
// comprehensive, it is tailored to the needs of the macOS app and not designed
// for external use, hence why most functions are undocumented and some are
// macOS-specific (e.g. ones dealing with the Metal graphics API).
// 
// External embedders should instead use `libboo-vt` or other related
// packages, which are extensively documented and designed from the ground up
// to be used in other software. Header files for which can be found in
// `include/boo/`.
#ifndef BOO_H
#define BOO_H

#ifdef __cplusplus
extern "C" {
#endif

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef _MSC_VER
#include <BaseTsd.h>
typedef SSIZE_T ssize_t;
#else
#include <sys/types.h>
#endif

//-------------------------------------------------------------------
// Macros

#define BOO_SUCCESS 0

// Symbol visibility for shared library builds. On Windows, functions
// are exported from the DLL when building and imported when consuming.
// On other platforms with GCC/Clang, functions are marked with default
// visibility so they remain accessible when the library is built with
// -fvisibility=hidden. For static library builds, define BOO_STATIC
// before including this header to make this a no-op.
#ifndef BOO_API
#if defined(BOO_STATIC)
  #define BOO_API
#elif defined(_WIN32) || defined(_WIN64)
  #ifdef BOO_BUILD_SHARED
    #define BOO_API __declspec(dllexport)
  #else
    #define BOO_API __declspec(dllimport)
  #endif
#elif defined(__GNUC__) && __GNUC__ >= 4
  #define BOO_API __attribute__((visibility("default")))
#else
  #define BOO_API
#endif
#endif

//-------------------------------------------------------------------
// Types

// Opaque types
typedef void* boo_app_t;
typedef void* boo_config_t;
typedef void* boo_surface_t;
typedef void* boo_inspector_t;

// All the types below are fully defined and must be kept in sync with
// their Zig counterparts. Any changes to these types MUST have an associated
// Zig change.
typedef enum {
  BOO_PLATFORM_INVALID,
  BOO_PLATFORM_MACOS,
  BOO_PLATFORM_IOS,
} boo_platform_e;

typedef enum {
  BOO_CLIPBOARD_STANDARD,
  BOO_CLIPBOARD_SELECTION,
  BOO_CLIPBOARD_PRIMARY,
} boo_clipboard_e;

// One representation of clipboard contents. The data is binary-safe with
// an explicit length; it is not necessarily null-terminated.
typedef struct {
  const char *mime;
  const char *data;
  size_t len;
} boo_clipboard_content_s;

// The payload for completing a clipboard read request. See
// boo_surface_complete_clipboard_request.
typedef struct {
  const boo_clipboard_content_s *contents;
  size_t contents_len;
  const char *const *available;
  size_t available_len;
  bool confirmed;
  bool remember;
} boo_clipboard_complete_s;

// The payload of a clipboard read confirmation request: the would-be
// completion contents plus the information shown in the permission
// prompt. See boo_runtime_confirm_read_clipboard_cb.
typedef struct {
  const boo_clipboard_content_s *contents;
  size_t contents_len;
  const char *const *available;
  size_t available_len;
  const char *name;
  bool can_remember;
} boo_clipboard_confirm_s;

typedef enum {
  BOO_CLIPBOARD_REQUEST_PASTE,
  BOO_CLIPBOARD_REQUEST_OSC_52_READ,
  BOO_CLIPBOARD_REQUEST_OSC_52_WRITE,
  BOO_CLIPBOARD_REQUEST_KITTY_READ,
  BOO_CLIPBOARD_REQUEST_KITTY_WRITE,
  BOO_CLIPBOARD_REQUEST_LIST,
} boo_clipboard_request_e;

// apprt.ClipboardReadResult
typedef enum {
  BOO_CLIPBOARD_READ_STARTED,
  BOO_CLIPBOARD_READ_UNAVAILABLE,
  BOO_CLIPBOARD_READ_UNSUPPORTED,
} boo_clipboard_read_result_e;

typedef enum {
  BOO_MOUSE_RELEASE,
  BOO_MOUSE_PRESS,
} boo_input_mouse_state_e;

typedef enum {
  BOO_MOUSE_UNKNOWN,
  BOO_MOUSE_LEFT,
  BOO_MOUSE_RIGHT,
  BOO_MOUSE_MIDDLE,
  BOO_MOUSE_FOUR,
  BOO_MOUSE_FIVE,
  BOO_MOUSE_SIX,
  BOO_MOUSE_SEVEN,
  BOO_MOUSE_EIGHT,
  BOO_MOUSE_NINE,
  BOO_MOUSE_TEN,
  BOO_MOUSE_ELEVEN,
} boo_input_mouse_button_e;

typedef enum {
  BOO_MOUSE_MOMENTUM_NONE,
  BOO_MOUSE_MOMENTUM_BEGAN,
  BOO_MOUSE_MOMENTUM_STATIONARY,
  BOO_MOUSE_MOMENTUM_CHANGED,
  BOO_MOUSE_MOMENTUM_ENDED,
  BOO_MOUSE_MOMENTUM_CANCELLED,
  BOO_MOUSE_MOMENTUM_MAY_BEGIN,
} boo_input_mouse_momentum_e;

typedef enum {
  BOO_COLOR_SCHEME_LIGHT = 0,
  BOO_COLOR_SCHEME_DARK = 1,
} boo_color_scheme_e;

// This is a packed struct (see src/input/mouse.zig) but the C standard
// afaik doesn't let us reliably define packed structs so we build it up
// from scratch.
typedef int boo_input_scroll_mods_t;

typedef enum {
  BOO_MODS_NONE = 0,
  BOO_MODS_SHIFT = 1 << 0,
  BOO_MODS_CTRL = 1 << 1,
  BOO_MODS_ALT = 1 << 2,
  BOO_MODS_SUPER = 1 << 3,
  BOO_MODS_CAPS = 1 << 4,
  BOO_MODS_NUM = 1 << 5,
  BOO_MODS_SHIFT_RIGHT = 1 << 6,
  BOO_MODS_CTRL_RIGHT = 1 << 7,
  BOO_MODS_ALT_RIGHT = 1 << 8,
  BOO_MODS_SUPER_RIGHT = 1 << 9,
} boo_input_mods_e;

typedef enum {
  BOO_BINDING_FLAGS_CONSUMED = 1 << 0,
  BOO_BINDING_FLAGS_ALL = 1 << 1,
  BOO_BINDING_FLAGS_GLOBAL = 1 << 2,
  BOO_BINDING_FLAGS_PERFORMABLE = 1 << 3,
} boo_binding_flags_e;

typedef enum {
  BOO_ACTION_RELEASE,
  BOO_ACTION_PRESS,
  BOO_ACTION_REPEAT,
} boo_input_action_e;

// Based on: https://www.w3.org/TR/uievents-code/
typedef enum {
  BOO_KEY_UNIDENTIFIED,

  // "Writing System Keys" § 3.1.1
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

  // "Functional Keys" § 3.1.2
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

  // "Control Pad Section" § 3.2
  BOO_KEY_DELETE,
  BOO_KEY_END,
  BOO_KEY_HELP,
  BOO_KEY_HOME,
  BOO_KEY_INSERT,
  BOO_KEY_PAGE_DOWN,
  BOO_KEY_PAGE_UP,

  // "Arrow Pad Section" § 3.3
  BOO_KEY_ARROW_DOWN,
  BOO_KEY_ARROW_LEFT,
  BOO_KEY_ARROW_RIGHT,
  BOO_KEY_ARROW_UP,

  // "Numpad Section" § 3.4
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

  // "Function Section" § 3.5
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

  // "Media Keys" § 3.6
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

  // "Legacy, Non-standard, and Special Keys" § 3.7
  BOO_KEY_COPY,
  BOO_KEY_CUT,
  BOO_KEY_PASTE,
} boo_input_key_e;

typedef struct {
  boo_input_action_e action;
  boo_input_mods_e mods;
  boo_input_mods_e consumed_mods;
  uint32_t keycode;
  const char* text;
  uint32_t unshifted_codepoint;
  bool composing;
} boo_input_key_s;

typedef enum {
  BOO_TRIGGER_PHYSICAL,
  BOO_TRIGGER_UNICODE,
  BOO_TRIGGER_CATCH_ALL,
} boo_input_trigger_tag_e;

typedef union {
  boo_input_key_e physical;
  uint32_t unicode;
  // catch_all has no payload
} boo_input_trigger_key_u;

typedef struct {
  boo_input_trigger_tag_e tag;
  boo_input_trigger_key_u key;
  boo_input_mods_e mods;
} boo_input_trigger_s;

typedef struct {
  const char* action_key;
  const char* action;
  const char* title;
  const char* description;
} boo_command_s;

typedef enum {
  BOO_BUILD_MODE_DEBUG,
  BOO_BUILD_MODE_RELEASE_SAFE,
  BOO_BUILD_MODE_RELEASE_FAST,
  BOO_BUILD_MODE_RELEASE_SMALL,
} boo_build_mode_e;

typedef struct {
  boo_build_mode_e build_mode;
  const char* version;
  uintptr_t version_len;
} boo_info_s;

typedef struct {
  const char* message;
} boo_diagnostic_s;

typedef struct {
  const char* ptr;
  uintptr_t len;
  bool sentinel;
} boo_string_s;

typedef struct {
  double tl_px_x;
  double tl_px_y;
  uint32_t offset_start;
  uint32_t offset_len;
  const char* text;
  uintptr_t text_len;
} boo_text_s;

typedef enum {
  BOO_POINT_ACTIVE,
  BOO_POINT_VIEWPORT,
  BOO_POINT_SCREEN,
  BOO_POINT_SURFACE,
} boo_point_tag_e;

typedef enum {
  BOO_POINT_COORD_EXACT,
  BOO_POINT_COORD_TOP_LEFT,
  BOO_POINT_COORD_BOTTOM_RIGHT,
} boo_point_coord_e;

typedef struct {
  boo_point_tag_e tag;
  boo_point_coord_e coord;
  uint32_t x;
  uint32_t y;
} boo_point_s;

typedef struct {
  boo_point_s top_left;
  boo_point_s bottom_right;
  bool rectangle;
} boo_selection_s;

typedef struct {
  const char* key;
  const char* value;
} boo_env_var_s;

typedef struct {
  void* nsview;
} boo_platform_macos_s;

typedef struct {
  void* uiview;
} boo_platform_ios_s;

typedef union {
  boo_platform_macos_s macos;
  boo_platform_ios_s ios;
} boo_platform_u;

typedef enum {
  BOO_SURFACE_CONTEXT_WINDOW = 0,
  BOO_SURFACE_CONTEXT_TAB = 1,
  BOO_SURFACE_CONTEXT_SPLIT = 2,
} boo_surface_context_e;

typedef struct {
  boo_platform_e platform_tag;
  boo_platform_u platform;
  void* userdata;
  double scale_factor;
  float font_size;
  const char* working_directory;
  const char* command;
  boo_env_var_s* env_vars;
  size_t env_var_count;
  const char* initial_input;
  bool wait_after_command;
  boo_surface_context_e context;
} boo_surface_config_s;

typedef struct {
  uint16_t columns;
  uint16_t rows;
  uint32_t width_px;
  uint32_t height_px;
  uint32_t cell_width_px;
  uint32_t cell_height_px;
} boo_surface_size_s;

// Config types

// config.Path
typedef struct {
  const char* path;
  bool optional;
} boo_config_path_s;

// config.Color
typedef struct {
  uint8_t r;
  uint8_t g;
  uint8_t b;
} boo_config_color_s;

// config.ColorList
typedef struct {
  const boo_config_color_s* colors;
  size_t len;
} boo_config_color_list_s;

// config.RepeatableCommand
typedef struct {
  const boo_command_s* commands;
  size_t len;
} boo_config_command_list_s;

// config.Palette
typedef struct {
  boo_config_color_s colors[256];
} boo_config_palette_s;

// config.QuickTerminalSize
typedef enum {
  BOO_QUICK_TERMINAL_SIZE_NONE,
  BOO_QUICK_TERMINAL_SIZE_PERCENTAGE,
  BOO_QUICK_TERMINAL_SIZE_PIXELS,
} boo_quick_terminal_size_tag_e;

typedef union {
  float percentage;
  uint32_t pixels;
} boo_quick_terminal_size_value_u;

typedef struct {
  boo_quick_terminal_size_tag_e tag;
  boo_quick_terminal_size_value_u value;
} boo_quick_terminal_size_s;

typedef struct {
  boo_quick_terminal_size_s primary;
  boo_quick_terminal_size_s secondary;
} boo_config_quick_terminal_size_s;

// config.Fullscreen
typedef enum {
  BOO_CONFIG_FULLSCREEN_FALSE,
  BOO_CONFIG_FULLSCREEN_TRUE,
  BOO_CONFIG_FULLSCREEN_NON_NATIVE,
  BOO_CONFIG_FULLSCREEN_NON_NATIVE_VISIBLE_MENU,
  BOO_CONFIG_FULLSCREEN_NON_NATIVE_PADDED_NOTCH,
} boo_config_fullscreen_e;

// apprt.Target.Key
typedef enum {
  BOO_TARGET_APP,
  BOO_TARGET_SURFACE,
} boo_target_tag_e;

typedef union {
  boo_surface_t surface;
} boo_target_u;

typedef struct {
  boo_target_tag_e tag;
  boo_target_u target;
} boo_target_s;

// apprt.action.SplitDirection
typedef enum {
  BOO_SPLIT_DIRECTION_RIGHT,
  BOO_SPLIT_DIRECTION_DOWN,
  BOO_SPLIT_DIRECTION_LEFT,
  BOO_SPLIT_DIRECTION_UP,
} boo_action_split_direction_e;

// apprt.action.GotoSplit
typedef enum {
  BOO_GOTO_SPLIT_PREVIOUS,
  BOO_GOTO_SPLIT_NEXT,
  BOO_GOTO_SPLIT_UP,
  BOO_GOTO_SPLIT_LEFT,
  BOO_GOTO_SPLIT_DOWN,
  BOO_GOTO_SPLIT_RIGHT,
} boo_action_goto_split_e;

// apprt.action.GotoWindow
typedef enum {
  BOO_GOTO_WINDOW_PREVIOUS,
  BOO_GOTO_WINDOW_NEXT,
} boo_action_goto_window_e;

// apprt.action.ResizeSplit.Direction
typedef enum {
  BOO_RESIZE_SPLIT_UP,
  BOO_RESIZE_SPLIT_DOWN,
  BOO_RESIZE_SPLIT_LEFT,
  BOO_RESIZE_SPLIT_RIGHT,
} boo_action_resize_split_direction_e;

// apprt.action.ResizeSplit
typedef struct {
  uint16_t amount;
  boo_action_resize_split_direction_e direction;
} boo_action_resize_split_s;

// apprt.action.MoveTab
typedef struct {
  ssize_t amount;
} boo_action_move_tab_s;

// apprt.action.GotoTab
typedef enum {
  BOO_GOTO_TAB_PREVIOUS = -1,
  BOO_GOTO_TAB_NEXT = -2,
  BOO_GOTO_TAB_LAST = -3,
} boo_action_goto_tab_e;

// apprt.action.Fullscreen
typedef enum {
  BOO_FULLSCREEN_NATIVE,
  BOO_FULLSCREEN_MACOS_NON_NATIVE,
  BOO_FULLSCREEN_MACOS_NON_NATIVE_VISIBLE_MENU,
  BOO_FULLSCREEN_MACOS_NON_NATIVE_PADDED_NOTCH,
} boo_action_fullscreen_e;

// apprt.action.FloatWindow
typedef enum {
  BOO_FLOAT_WINDOW_ON,
  BOO_FLOAT_WINDOW_OFF,
  BOO_FLOAT_WINDOW_TOGGLE,
} boo_action_float_window_e;

// apprt.action.SecureInput
typedef enum {
  BOO_SECURE_INPUT_ON,
  BOO_SECURE_INPUT_OFF,
  BOO_SECURE_INPUT_TOGGLE,
} boo_action_secure_input_e;

// apprt.action.Inspector
typedef enum {
  BOO_INSPECTOR_TOGGLE,
  BOO_INSPECTOR_SHOW,
  BOO_INSPECTOR_HIDE,
} boo_action_inspector_e;

// apprt.action.ExportTerminalIO.C
typedef struct {
  const char* contents;
  size_t len;
} boo_action_export_terminal_io_s;

// apprt.action.QuitTimer
typedef enum {
  BOO_QUIT_TIMER_START,
  BOO_QUIT_TIMER_STOP,
} boo_action_quit_timer_e;

// apprt.action.Readonly
typedef enum {
  BOO_READONLY_OFF,
  BOO_READONLY_ON,
} boo_action_readonly_e;

// apprt.action.DesktopNotification.C
typedef struct {
  const char* title;
  const char* body;
} boo_action_desktop_notification_s;

// apprt.action.SetTitle.C
typedef struct {
  const char* title;
} boo_action_set_title_s;

// apprt.action.PromptTitle
typedef enum {
  BOO_PROMPT_TITLE_SURFACE,
  BOO_PROMPT_TITLE_TAB,
  BOO_PROMPT_TITLE_WINDOW,
} boo_action_prompt_title_e;

// apprt.action.Pwd.C
typedef struct {
  const char* pwd;
} boo_action_pwd_s;

// apprt.action.OpenConfig
typedef enum {
  // Open the config in the OS default editor.
  BOO_ACTION_OPEN_CONFIG_OS_OPEN,
  // Open the config in a new window using $EDITOR or $VISUAL
  BOO_ACTION_OPEN_CONFIG_NEW_WINDOW,
} boo_action_open_config_e;

// terminal.MouseShape
typedef enum {
  BOO_MOUSE_SHAPE_DEFAULT,
  BOO_MOUSE_SHAPE_CONTEXT_MENU,
  BOO_MOUSE_SHAPE_HELP,
  BOO_MOUSE_SHAPE_POINTER,
  BOO_MOUSE_SHAPE_PROGRESS,
  BOO_MOUSE_SHAPE_WAIT,
  BOO_MOUSE_SHAPE_CELL,
  BOO_MOUSE_SHAPE_CROSSHAIR,
  BOO_MOUSE_SHAPE_TEXT,
  BOO_MOUSE_SHAPE_VERTICAL_TEXT,
  BOO_MOUSE_SHAPE_ALIAS,
  BOO_MOUSE_SHAPE_COPY,
  BOO_MOUSE_SHAPE_MOVE,
  BOO_MOUSE_SHAPE_NO_DROP,
  BOO_MOUSE_SHAPE_NOT_ALLOWED,
  BOO_MOUSE_SHAPE_GRAB,
  BOO_MOUSE_SHAPE_GRABBING,
  BOO_MOUSE_SHAPE_ALL_SCROLL,
  BOO_MOUSE_SHAPE_COL_RESIZE,
  BOO_MOUSE_SHAPE_ROW_RESIZE,
  BOO_MOUSE_SHAPE_N_RESIZE,
  BOO_MOUSE_SHAPE_E_RESIZE,
  BOO_MOUSE_SHAPE_S_RESIZE,
  BOO_MOUSE_SHAPE_W_RESIZE,
  BOO_MOUSE_SHAPE_NE_RESIZE,
  BOO_MOUSE_SHAPE_NW_RESIZE,
  BOO_MOUSE_SHAPE_SE_RESIZE,
  BOO_MOUSE_SHAPE_SW_RESIZE,
  BOO_MOUSE_SHAPE_EW_RESIZE,
  BOO_MOUSE_SHAPE_NS_RESIZE,
  BOO_MOUSE_SHAPE_NESW_RESIZE,
  BOO_MOUSE_SHAPE_NWSE_RESIZE,
  BOO_MOUSE_SHAPE_ZOOM_IN,
  BOO_MOUSE_SHAPE_ZOOM_OUT,
} boo_action_mouse_shape_e;

// apprt.action.MouseVisibility
typedef enum {
  BOO_MOUSE_VISIBLE,
  BOO_MOUSE_HIDDEN,
} boo_action_mouse_visibility_e;

// apprt.action.MouseOverLink
typedef struct {
  const char* url;
  size_t len;
} boo_action_mouse_over_link_s;

// apprt.action.SizeLimit
typedef struct {
  uint32_t min_width;
  uint32_t min_height;
  uint32_t max_width;
  uint32_t max_height;
} boo_action_size_limit_s;

// apprt.action.InitialSize
typedef struct {
  uint32_t width;
  uint32_t height;
} boo_action_initial_size_s;

// apprt.action.ResizeWindow
typedef struct {
  uint32_t width;
  uint32_t height;
} boo_action_resize_window_s;

// apprt.action.CellSize
typedef struct {
  uint32_t width;
  uint32_t height;
} boo_action_cell_size_s;

// renderer.Health
typedef enum {
  BOO_RENDERER_HEALTH_HEALTHY,
  BOO_RENDERER_HEALTH_UNHEALTHY,
} boo_action_renderer_health_e;

// apprt.action.KeySequence
typedef struct {
  bool active;
  boo_input_trigger_s trigger;
} boo_action_key_sequence_s;

// apprt.action.KeyTable.Tag
typedef enum {
  BOO_KEY_TABLE_ACTIVATE,
  BOO_KEY_TABLE_DEACTIVATE,
  BOO_KEY_TABLE_DEACTIVATE_ALL,
} boo_action_key_table_tag_e;

// apprt.action.KeyTable.CValue
typedef union {
  struct {
    const char *name;
    size_t len;
  } activate;
} boo_action_key_table_u;

// apprt.action.KeyTable.C
typedef struct {
  boo_action_key_table_tag_e tag;
  boo_action_key_table_u value;
} boo_action_key_table_s;

// apprt.action.ColorKind
typedef enum {
  BOO_ACTION_COLOR_KIND_FOREGROUND = -1,
  BOO_ACTION_COLOR_KIND_BACKGROUND = -2,
  BOO_ACTION_COLOR_KIND_CURSOR = -3,
} boo_action_color_kind_e;

// apprt.action.ColorChange
typedef struct {
  boo_action_color_kind_e kind;
  uint8_t r;
  uint8_t g;
  uint8_t b;
} boo_action_color_change_s;

// apprt.action.ConfigChange
typedef struct {
  boo_config_t config;
} boo_action_config_change_s;

// apprt.action.ReloadConfig
typedef struct {
  bool soft;
} boo_action_reload_config_s;

// apprt.action.OpenUrlKind
typedef enum {
  BOO_ACTION_OPEN_URL_KIND_UNKNOWN,
  BOO_ACTION_OPEN_URL_KIND_TEXT,
  BOO_ACTION_OPEN_URL_KIND_HTML,
  BOO_ACTION_OPEN_URL_KIND_OSC8,
} boo_action_open_url_kind_e;

// apprt.action.OpenUrl.C
typedef struct {
  boo_action_open_url_kind_e kind;
  const char* url;
  uintptr_t len;
} boo_action_open_url_s;

// apprt.action.CloseTabMode
typedef enum {
  BOO_ACTION_CLOSE_TAB_MODE_THIS,
  BOO_ACTION_CLOSE_TAB_MODE_OTHER,
  BOO_ACTION_CLOSE_TAB_MODE_RIGHT,
} boo_action_close_tab_mode_e;

// apprt.surface.Message.ChildExited
typedef struct {
  uint32_t exit_code;
  uint64_t timetime_ms;
} boo_surface_message_childexited_s;

// terminal.osc.Command.ProgressReport.State
typedef enum {
  BOO_PROGRESS_STATE_REMOVE,
  BOO_PROGRESS_STATE_SET,
  BOO_PROGRESS_STATE_ERROR,
  BOO_PROGRESS_STATE_INDETERMINATE,
  BOO_PROGRESS_STATE_PAUSE,
} boo_action_progress_report_state_e;

// terminal.osc.Command.ProgressReport.C
typedef struct {
  boo_action_progress_report_state_e state;
  // -1 if no progress was reported, otherwise 0-100 indicating percent
  // completeness.
  int8_t progress;
} boo_action_progress_report_s;

// apprt.action.CommandFinished.C
typedef struct {
  // -1 if no exit code was reported, otherwise 0-255
  int16_t exit_code;
  // number of nanoseconds that command was running for
  uint64_t duration;
} boo_action_command_finished_s;

// apprt.action.StartSearch.C
typedef struct {
  const char* needle;
} boo_action_start_search_s;

// apprt.action.SearchTotal
typedef struct {
  ssize_t total;
} boo_action_search_total_s;

// apprt.action.SearchSelected
typedef struct {
  ssize_t selected;
} boo_action_search_selected_s;

// terminal.Scrollbar
typedef struct {
  uint64_t total;
  uint64_t offset;
  uint64_t len;
} boo_action_scrollbar_s;

// apprt.Action.Key
typedef enum {
  BOO_ACTION_QUIT,
  BOO_ACTION_NEW_WINDOW,
  BOO_ACTION_NEW_TAB,
  BOO_ACTION_CLOSE_TAB,
  BOO_ACTION_NEW_SPLIT,
  BOO_ACTION_CLOSE_ALL_WINDOWS,
  BOO_ACTION_TOGGLE_MAXIMIZE,
  BOO_ACTION_TOGGLE_FULLSCREEN,
  BOO_ACTION_TOGGLE_TAB_OVERVIEW,
  BOO_ACTION_TOGGLE_WINDOW_DECORATIONS,
  BOO_ACTION_TOGGLE_QUICK_TERMINAL,
  BOO_ACTION_TOGGLE_COMMAND_PALETTE,
  BOO_ACTION_TOGGLE_VISIBILITY,
  BOO_ACTION_TOGGLE_BACKGROUND_OPACITY,
  BOO_ACTION_MOVE_TAB,
  BOO_ACTION_GOTO_TAB,
  BOO_ACTION_GOTO_SPLIT,
  BOO_ACTION_GOTO_WINDOW,
  BOO_ACTION_RESIZE_SPLIT,
  BOO_ACTION_EQUALIZE_SPLITS,
  BOO_ACTION_TOGGLE_SPLIT_ZOOM,
  BOO_ACTION_PRESENT_TERMINAL,
  BOO_ACTION_SIZE_LIMIT,
  BOO_ACTION_RESET_WINDOW_SIZE,
  BOO_ACTION_INITIAL_SIZE,
  BOO_ACTION_CELL_SIZE,
  BOO_ACTION_SCROLLBAR,
  BOO_ACTION_RENDER,
  BOO_ACTION_INSPECTOR,
  BOO_ACTION_SHOW_GTK_INSPECTOR,
  BOO_ACTION_RENDER_INSPECTOR,
  BOO_ACTION_EXPORT_TERMINAL_IO,
  BOO_ACTION_DESKTOP_NOTIFICATION,
  BOO_ACTION_SET_TITLE,
  BOO_ACTION_SET_TAB_TITLE,
  BOO_ACTION_SET_WINDOW_TITLE,
  BOO_ACTION_PROMPT_TITLE,
  BOO_ACTION_PWD,
  BOO_ACTION_MOUSE_SHAPE,
  BOO_ACTION_MOUSE_VISIBILITY,
  BOO_ACTION_MOUSE_OVER_LINK,
  BOO_ACTION_RENDERER_HEALTH,
  BOO_ACTION_OPEN_CONFIG,
  BOO_ACTION_QUIT_TIMER,
  BOO_ACTION_FLOAT_WINDOW,
  BOO_ACTION_SECURE_INPUT,
  BOO_ACTION_KEY_SEQUENCE,
  BOO_ACTION_KEY_TABLE,
  BOO_ACTION_COLOR_CHANGE,
  BOO_ACTION_RELOAD_CONFIG,
  BOO_ACTION_CONFIG_CHANGE,
  BOO_ACTION_CLOSE_WINDOW,
  BOO_ACTION_RING_BELL,
  BOO_ACTION_SELECTION_CHANGED,
  BOO_ACTION_UNDO,
  BOO_ACTION_REDO,
  BOO_ACTION_CHECK_FOR_UPDATES,
  BOO_ACTION_OPEN_URL,
  BOO_ACTION_SHOW_CHILD_EXITED,
  BOO_ACTION_PROGRESS_REPORT,
  BOO_ACTION_SHOW_ON_SCREEN_KEYBOARD,
  BOO_ACTION_COMMAND_FINISHED,
  BOO_ACTION_START_SEARCH,
  BOO_ACTION_END_SEARCH,
  BOO_ACTION_SEARCH_TOTAL,
  BOO_ACTION_SEARCH_SELECTED,
  BOO_ACTION_READONLY,
  BOO_ACTION_COPY_TITLE_TO_CLIPBOARD,
  BOO_ACTION_MOVE_TAB_TO_NEW_WINDOW,
  BOO_ACTION_RESIZE_WINDOW,
} boo_action_tag_e;

typedef union {
  boo_action_split_direction_e new_split;
  boo_action_fullscreen_e toggle_fullscreen;
  boo_action_move_tab_s move_tab;
  boo_action_goto_tab_e goto_tab;
  boo_action_goto_split_e goto_split;
  boo_action_goto_window_e goto_window;
  boo_action_resize_split_s resize_split;
  boo_action_size_limit_s size_limit;
  boo_action_initial_size_s initial_size;
  boo_action_resize_window_s resize_window;
  boo_action_cell_size_s cell_size;
  boo_action_scrollbar_s scrollbar;
  boo_action_inspector_e inspector;
  boo_action_export_terminal_io_s export_terminal_io;
  boo_action_desktop_notification_s desktop_notification;
  boo_action_set_title_s set_title;
  boo_action_set_title_s set_tab_title;
  boo_action_prompt_title_e prompt_title;
  boo_action_pwd_s pwd;
  boo_action_mouse_shape_e mouse_shape;
  boo_action_mouse_visibility_e mouse_visibility;
  boo_action_mouse_over_link_s mouse_over_link;
  boo_action_renderer_health_e renderer_health;
  boo_action_quit_timer_e quit_timer;
  boo_action_float_window_e float_window;
  boo_action_secure_input_e secure_input;
  boo_action_key_sequence_s key_sequence;
  boo_action_key_table_s key_table;
  boo_action_color_change_s color_change;
  boo_action_reload_config_s reload_config;
  boo_action_config_change_s config_change;
  boo_action_open_url_s open_url;
  boo_action_close_tab_mode_e close_tab_mode;
  boo_surface_message_childexited_s child_exited;
  boo_action_progress_report_s progress_report;
  boo_action_command_finished_s command_finished;
  boo_action_start_search_s start_search;
  boo_action_search_total_s search_total;
  boo_action_search_selected_s search_selected;
  boo_action_readonly_e readonly;
  boo_action_open_config_e open_config;
} boo_action_u;

typedef struct {
  boo_action_tag_e tag;
  boo_action_u action;
} boo_action_s;

typedef void (*boo_runtime_wakeup_cb)(void*);
typedef boo_clipboard_read_result_e (*boo_runtime_read_clipboard_cb)(
    void*,
    boo_clipboard_e,
    void*,
    const char* const*,
    size_t,
    bool);
typedef void (*boo_runtime_confirm_read_clipboard_cb)(
    void*,
    const boo_clipboard_confirm_s*,
    void*,
    boo_clipboard_request_e);
typedef void (*boo_runtime_write_clipboard_cb)(void*,
                                                   boo_clipboard_e,
                                                   const boo_clipboard_content_s*,
                                                   size_t,
                                                   bool);
typedef void (*boo_runtime_close_surface_cb)(void*, bool);
typedef bool (*boo_runtime_action_cb)(boo_app_t,
                                          boo_target_s,
                                          boo_action_s);

typedef struct {
  void* userdata;
  bool supports_selection_clipboard;
  boo_runtime_wakeup_cb wakeup_cb;
  boo_runtime_action_cb action_cb;
  boo_runtime_read_clipboard_cb read_clipboard_cb;
  boo_runtime_confirm_read_clipboard_cb confirm_read_clipboard_cb;
  boo_runtime_write_clipboard_cb write_clipboard_cb;
  boo_runtime_close_surface_cb close_surface_cb;
} boo_runtime_config_s;

// apprt.ipc.Target.Key
typedef enum {
  BOO_IPC_TARGET_CLASS,
  BOO_IPC_TARGET_DETECT,
} boo_ipc_target_tag_e;

typedef union {
  char *klass;
} boo_ipc_target_u;

typedef struct {
  boo_ipc_target_tag_e tag;
  boo_ipc_target_u target;
} chostty_ipc_target_s;

// apprt.ipc.Action.NewWindow
typedef struct {
  // This should be a null terminated list of strings.
  const char **arguments;
} boo_ipc_action_new_window_s;

typedef union {
  boo_ipc_action_new_window_s new_window;
} boo_ipc_action_u;

// apprt.ipc.Action.Key
typedef enum {
  BOO_IPC_ACTION_NEW_WINDOW,
  BOO_IPC_ACTION_NEW_TAB,
  BOO_IPC_ACTION_TOGGLE_QUICK_TERMINAL,
} boo_ipc_action_tag_e;

//-------------------------------------------------------------------
// Published API

BOO_API int boo_init(uintptr_t, char**);
BOO_API void boo_cli_try_action(void);
BOO_API boo_info_s boo_info(void);
BOO_API const char* boo_translate(const char*);
BOO_API void boo_string_free(boo_string_s);

BOO_API boo_config_t boo_config_new();
BOO_API void boo_config_free(boo_config_t);
BOO_API boo_config_t boo_config_clone(boo_config_t);
BOO_API void boo_config_load_cli_args(boo_config_t);
BOO_API void boo_config_load_file(boo_config_t, const char*);
BOO_API void boo_config_load_default_files(boo_config_t);
BOO_API void boo_config_load_recursive_files(boo_config_t);
BOO_API void boo_config_finalize(boo_config_t);
BOO_API bool boo_config_get(boo_config_t, void*, const char*, uintptr_t);
BOO_API boo_input_trigger_s boo_config_trigger(boo_config_t,
                                                              const char*,
                                                              uintptr_t);
BOO_API bool boo_config_key_is_binding(boo_config_t, boo_input_key_s);
BOO_API uint32_t boo_config_diagnostics_count(boo_config_t);
BOO_API boo_diagnostic_s boo_config_get_diagnostic(boo_config_t, uint32_t);
BOO_API boo_string_s boo_config_open_path(void);

BOO_API boo_app_t boo_app_new(const boo_runtime_config_s*,
                                             boo_config_t);
BOO_API void boo_app_free(boo_app_t);
BOO_API void boo_app_tick(boo_app_t);
BOO_API void* boo_app_userdata(boo_app_t);
BOO_API void boo_app_set_focus(boo_app_t, bool);
BOO_API bool boo_app_key(boo_app_t, boo_input_key_s);
BOO_API void boo_app_keyboard_changed(boo_app_t);
BOO_API void boo_app_open_config(boo_app_t);
BOO_API void boo_app_update_config(boo_app_t, boo_config_t);
BOO_API bool boo_app_needs_confirm_quit(boo_app_t);
BOO_API bool boo_app_has_global_keybinds(boo_app_t);
BOO_API void boo_app_set_color_scheme(boo_app_t, boo_color_scheme_e);

BOO_API boo_surface_config_s boo_surface_config_new();

BOO_API boo_surface_t boo_surface_new(boo_app_t,
                                                     const boo_surface_config_s*);
BOO_API void boo_surface_free(boo_surface_t);
BOO_API void* boo_surface_userdata(boo_surface_t);
BOO_API boo_app_t boo_surface_app(boo_surface_t);
BOO_API boo_surface_config_s boo_surface_inherited_config(boo_surface_t, boo_surface_context_e);
BOO_API void boo_surface_update_config(boo_surface_t, boo_config_t);
BOO_API bool boo_surface_needs_confirm_quit(boo_surface_t);
BOO_API bool boo_surface_process_exited(boo_surface_t);
BOO_API void boo_surface_refresh(boo_surface_t);
BOO_API void boo_surface_draw(boo_surface_t);
BOO_API void boo_surface_set_content_scale(boo_surface_t, double, double);
BOO_API void boo_surface_set_focus(boo_surface_t, bool);
BOO_API void boo_surface_set_occlusion(boo_surface_t, bool);
BOO_API void boo_surface_set_size(boo_surface_t, uint32_t, uint32_t);
BOO_API boo_surface_size_s boo_surface_size(boo_surface_t);
BOO_API uint64_t boo_surface_foreground_pid(boo_surface_t);
BOO_API boo_string_s boo_surface_tty_name(boo_surface_t);
BOO_API void boo_surface_set_color_scheme(boo_surface_t,
                                                     boo_color_scheme_e);
BOO_API boo_input_mods_e boo_surface_key_translation_mods(boo_surface_t,
                                                                         boo_input_mods_e);
BOO_API bool boo_surface_key(boo_surface_t, boo_input_key_s);
BOO_API bool boo_surface_key_is_binding(boo_surface_t,
                                                   boo_input_key_s,
                                                   boo_binding_flags_e*);
BOO_API void boo_surface_restore_output(boo_surface_t, const char*, uintptr_t);
BOO_API void boo_surface_text(boo_surface_t, const char*, uintptr_t);
BOO_API void boo_surface_paste_text(boo_surface_t, const char*, uintptr_t);
BOO_API void boo_surface_preedit(boo_surface_t, const char*, uintptr_t);
BOO_API bool boo_surface_mouse_captured(boo_surface_t);
BOO_API bool boo_surface_mouse_button(boo_surface_t,
                                                 boo_input_mouse_state_e,
                                                 boo_input_mouse_button_e,
                                                 boo_input_mods_e);
BOO_API void boo_surface_mouse_pos(boo_surface_t,
                                              double,
                                              double,
                                              boo_input_mods_e);
BOO_API void boo_surface_mouse_scroll(boo_surface_t,
                                                 double,
                                                 double,
                                                 boo_input_scroll_mods_t);
BOO_API void boo_surface_mouse_pressure(boo_surface_t, uint32_t, double);
BOO_API void boo_surface_ime_point(boo_surface_t, double*, double*, double*, double*);
BOO_API void boo_surface_request_close(boo_surface_t);
BOO_API void boo_surface_split(boo_surface_t, boo_action_split_direction_e);
BOO_API void boo_surface_split_focus(boo_surface_t,
                                                boo_action_goto_split_e);
BOO_API void boo_surface_split_resize(boo_surface_t,
                                                 boo_action_resize_split_direction_e,
                                                 uint16_t);
BOO_API void boo_surface_split_equalize(boo_surface_t);
BOO_API bool boo_surface_binding_action(boo_surface_t, const char*, uintptr_t);
BOO_API void boo_surface_complete_clipboard_request(
    boo_surface_t,
    const boo_clipboard_complete_s*,
    void*);
BOO_API void boo_surface_deny_clipboard_request(boo_surface_t,
                                                           void*);
BOO_API bool boo_surface_has_selection(boo_surface_t);
BOO_API bool boo_surface_read_selection(boo_surface_t, boo_text_s*);
BOO_API bool boo_surface_read_output(boo_surface_t, size_t, bool, boo_text_s*);
BOO_API bool boo_surface_read_command(boo_surface_t, size_t, bool*, boo_text_s*);
BOO_API size_t boo_surface_failed_rows(boo_surface_t, uint32_t*, size_t);
BOO_API bool boo_surface_read_hidden_command(boo_surface_t, boo_text_s*);
BOO_API bool boo_surface_read_text(boo_surface_t,
                                              boo_selection_s,
                                              boo_text_s*);
BOO_API void boo_surface_free_text(boo_surface_t, boo_text_s*);

#ifdef __APPLE__
BOO_API void boo_surface_set_display_id(boo_surface_t, uint32_t);
BOO_API void* boo_surface_quicklook_font(boo_surface_t);
BOO_API bool boo_surface_quicklook_word(boo_surface_t, boo_text_s*);
#endif

BOO_API boo_inspector_t boo_surface_inspector(boo_surface_t);
BOO_API void boo_inspector_free(boo_surface_t);
BOO_API void boo_inspector_set_focus(boo_inspector_t, bool);
BOO_API void boo_inspector_set_content_scale(boo_inspector_t, double, double);
BOO_API void boo_inspector_set_size(boo_inspector_t, uint32_t, uint32_t);
BOO_API void boo_inspector_mouse_button(boo_inspector_t,
                                                   boo_input_mouse_state_e,
                                                   boo_input_mouse_button_e,
                                                   boo_input_mods_e);
BOO_API void boo_inspector_mouse_pos(boo_inspector_t, double, double);
BOO_API void boo_inspector_mouse_scroll(boo_inspector_t,
                                                   double,
                                                   double,
                                                   boo_input_scroll_mods_t);
BOO_API void boo_inspector_key(boo_inspector_t,
                                          boo_input_action_e,
                                          boo_input_key_e,
                                          boo_input_mods_e);
BOO_API void boo_inspector_text(boo_inspector_t, const char*);

#ifdef __APPLE__
BOO_API bool boo_inspector_metal_init(boo_inspector_t, void*);
BOO_API void boo_inspector_metal_render(boo_inspector_t, void*, void*);
BOO_API bool boo_inspector_metal_shutdown(boo_inspector_t);
#endif

// APIs I'd like to get rid of eventually but are still needed for now.
// Don't use these unless you know what you're doing.
BOO_API void boo_set_window_background_blur(boo_app_t, void*);

// Benchmark API, if available.
BOO_API bool boo_benchmark_cli(const char*, const char*);

#ifdef __cplusplus
}
#endif

#endif /* BOO_H */
