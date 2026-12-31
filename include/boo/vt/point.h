/**
 * @file point.h
 *
 * Terminal point types for referencing locations in the terminal grid.
 */

#ifndef BOO_VT_POINT_H
#define BOO_VT_POINT_H

#include <stdint.h>

#include <boo/vt/types.h>

#ifdef __cplusplus
extern "C" {
#endif

/** @defgroup point Point
 *
 * Types for referencing x/y positions in the terminal grid under
 * different coordinate systems (active area, viewport, full screen,
 * scrollback history).
 *
 * @{
 */

/**
 * A coordinate in the terminal grid.
 *
 * @ingroup point
 */
typedef struct {
  /** Column (0-indexed). */
  uint16_t x;

  /** Row (0-indexed). May exceed page size for screen/history tags. */
  uint32_t y;
} BooPointCoordinate;

/**
 * Point reference tag.
 *
 * Determines which coordinate system a point uses.
 *
 * @ingroup point
 */
typedef enum BOO_ENUM_TYPED {
  /** Active area where the cursor can move. */
  BOO_POINT_TAG_ACTIVE = 0,

  /** Visible viewport (changes when scrolled). */
  BOO_POINT_TAG_VIEWPORT = 1,

  /** Full screen including scrollback. */
  BOO_POINT_TAG_SCREEN = 2,

  /** Scrollback history only (before active area). */
  BOO_POINT_TAG_HISTORY = 3,
  BOO_POINT_TAG_MAX_VALUE = BOO_ENUM_MAX_VALUE,
  } BooPointTag;

/**
 * Point value union.
 *
 * @ingroup point
 */
typedef union {
  /** Coordinate (used for all tag variants). */
  BooPointCoordinate coordinate;

  /** Padding for ABI compatibility. Do not use. */
  uint64_t _padding[2];
} BooPointValue;

/**
 * Tagged union for a point in the terminal grid.
 *
 * @ingroup point
 */
typedef struct {
  BooPointTag tag;
  BooPointValue value;
} BooPoint;

/** @} */

#ifdef __cplusplus
}
#endif

#endif /* BOO_VT_POINT_H */
