/**
 * @file style.h
 *
 * Terminal cell style types.
 */

#ifndef BOO_VT_STYLE_H
#define BOO_VT_STYLE_H

#include <boo/vt/color.h>
#include <boo/vt/types.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/** @defgroup style Style
 *
 * Terminal cell style attributes.
 *
 * A style describes the visual attributes of a terminal cell, including
 * foreground, background, and underline colors, as well as flags for
 * bold, italic, underline, and other text decorations.
 *
 * @{
 */

/**
 * Style identifier type.
 *
 * Used to look up the full style from a grid reference.
 * Obtain this from a cell via BOO_CELL_DATA_STYLE_ID.
 *
 * @ingroup style
 */
typedef uint16_t BooStyleId;

/**
 * Style color tags.
 *
 * These values identify the type of color in a style color.
 * Use the tag to determine which field in the color value union to access.
 *
 * @ingroup style
 */
typedef enum BOO_ENUM_TYPED {
  BOO_STYLE_COLOR_NONE = 0,
  BOO_STYLE_COLOR_PALETTE = 1,
  BOO_STYLE_COLOR_RGB = 2,
  BOO_STYLE_COLOR_TAG_MAX_VALUE = BOO_ENUM_MAX_VALUE,
  } BooStyleColorTag;

/**
 * Style color value union.
 *
 * Use the tag to determine which field is active.
 *
 * @ingroup style
 */
typedef union {
  BooColorPaletteIndex palette;
  BooColorRgb rgb;
  uint64_t _padding;
} BooStyleColorValue;

/**
 * Style color (tagged union).
 *
 * A color used in a style attribute. Can be unset (none), a palette
 * index, or a direct RGB value.
 *
 * @ingroup style
 */
typedef struct {
  BooStyleColorTag tag;
  BooStyleColorValue value;
} BooStyleColor;

/**
 * Terminal cell style.
 *
 * Describes the complete visual style for a terminal cell, including
 * foreground, background, and underline colors, as well as text
 * decoration flags. The underline field uses the same values as
 * BooSgrUnderline.
 *
 * This is a sized struct. Use BOO_INIT_SIZED() to initialize it.
 *
 * @ingroup style
 */
typedef struct {
  size_t size;
  BooStyleColor fg_color;
  BooStyleColor bg_color;
  BooStyleColor underline_color;
  bool bold;
  bool italic;
  bool faint;
  bool blink;
  bool inverse;
  bool invisible;
  bool strikethrough;
  bool overline;
  int underline; /**< One of BOO_SGR_UNDERLINE_* values */
} BooStyle;

/**
 * Get the default style.
 *
 * Initializes the style to the default values (no colors, no flags).
 *
 * @param style Pointer to the style to initialize
 *
 * @ingroup style
 */
BOO_API void boo_style_default(BooStyle* style);

/**
 * Check if a style is the default style.
 *
 * Returns true if all colors are unset and all flags are off.
 *
 * @param style Pointer to the style to check
 * @return true if the style is the default style
 *
 * @ingroup style
 */
BOO_API bool boo_style_is_default(const BooStyle* style);

#ifdef __cplusplus
}
#endif

/** @} */

#endif /* BOO_VT_STYLE_H */
