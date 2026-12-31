/**
 * @file search.h
 *
 * Search terminal contents, including scrollback, for a string.
 */

#ifndef BOO_VT_SEARCH_H
#define BOO_VT_SEARCH_H

#include <stddef.h>
#include <boo/vt/allocator.h>
#include <boo/vt/selection.h>
#include <boo/vt/types.h>

#ifdef __cplusplus
extern "C" {
#endif

/** @defgroup search Search
 *
 * Search a terminal for a string, covering the active area and
 * scrollback of both the primary and alternate screens.
 *
 * A BooSearch searches the terminal it was created with for a
 * needle set with BOO_SEARCH_OPT_NEEDLE. It handles the hard
 * parts of terminal search internally: results stay in sync with the
 * live screens, survive primary/alternate screen switches (entering
 * and leaving a fullscreen app such as vim does not restart a
 * scrollback search), and recover from resize, reflow, resets, and
 * scrollback pruning.
 *
 * A search starts idle. Setting the needle starts the search,
 * changing it restarts the search from scratch, and clearing it
 * returns the search to idle. Matching is byte-exact except ASCII
 * letters, which compare case-insensitively.
 *
 * ## Driving a search
 *
 * Searching a large scrollback takes time, so the work is split into
 * small steps the caller drives so that the caller can control
 * performance more directly:
 *
 * - boo_search_tick() makes a bounded amount of progress on data
 *   the search has already copied. It never touches the terminal, 
 *   meaning it can be safely called from a thread.
 * - boo_search_feed() reads the terminal to copy in more data and
 *   pick up terminal changes. Feeding is the only way the search
 *   learns that the terminal changed, so keep feeding periodically
 *   while the search is in use. This requires exclusive terminal access.
 * - boo_search_run() is a blocking convenience that feeds and
 *   ticks until the search is caught up.
 *
 * BOO_SEARCH_STATUS_COMPLETE means the search is caught up with
 * the terminal as of the last feed. It never means finished forever,
 * since later terminal writes require another feed to be seen.
 *
 * ## Matches are selections
 *
 * Every match is returned as a BooSelection snapshot with
 * rectangle set to false, so the existing selection APIs all work on
 * matches: boo_terminal_selection_format_buf() to copy the
 * matched text, boo_terminal_point_from_grid_ref() with
 * BOO_POINT_TAG_VIEWPORT to position highlight rectangles,
 * boo_terminal_selection_contains() for hit testing, and
 * boo_terminal_set() with BOO_TERMINAL_OPT_SELECTION to make
 * a match the terminal's selection.
 *
 * Returned matches follow the usual snapshot lifetime rules: they are
 * only valid until the next operation that modifies the terminal,
 * including boo_terminal_vt_write(), resize, reset, and free.
 * Read matches after a feed, use them before the terminal changes
 * again, and re-read them rather than caching them. The selected
 * match is kept accurate internally across terminal changes, so the
 * safe way to follow a match is to re-read
 * BOO_SEARCH_DATA_SELECTED_MATCH after each feed.
 *
 * ## Lifetime
 *
 * The search borrows the terminal it was created with and never frees
 * it. Any number of searches, alongside other terminal readers such
 * as formatters and render states, may share one terminal.
 *
 * The search and its terminal can be freed in either order. Freeing
 * the search first releases tracked state it holds within the
 * terminal. If the terminal is freed first, the search detects this:
 * calls that need the terminal, and boo_search_tick(), return
 * BOO_INVALID_VALUE, reads
 * return whatever the search last saw, and boo_search_free()
 * releases only search-owned memory. A search cannot be rebound, so
 * searching another terminal means creating a new search.
 *
 * ## Threading
 *
 * The library creates no threads. Calls on one BooSearch are not
 * safe to make concurrently with each other, so the caller must
 * serialize them.
 *
 * Functions that touch the terminal (boo_search_new(),
 * boo_search_feed(), boo_search_run(), boo_search_set()
 * with the needle and select options, and boo_search_free()) must
 * also be serialized with all other access to the same terminal.
 *
 * Everything else (boo_search_tick(), boo_search_get(), and
 * boo_search_get_multi()) only touches memory owned by the search
 * and is safe to call while another thread modifies the terminal.
 * This split is how Boo runs search on a background thread: tick
 * freely, and take the terminal lock only to feed. Reading returned
 * match values is always safe, but passing them to APIs that take the
 * terminal follows the terminal serialization rule above.
 *
 * ## Example
 *
 * @snippet c-vt-search/src/main.c search-main
 *
 * @{
 */

/**
 * Progress state of a search.
 *
 * @ingroup search
 */
typedef enum BOO_ENUM_TYPED {
  /**
   * boo_search_tick() can make progress without terminal access.
   */
  BOO_SEARCH_STATUS_RUNNING = 0,

  /**
   * Blocked until boo_search_feed(). This is also the state right
   * after a needle is set, since the search has not yet seen the
   * terminal.
   */
  BOO_SEARCH_STATUS_FEED_REQUIRED = 1,

  /**
   * Caught up with the terminal state as of the last feed. This never
   * means finished forever, since later terminal writes require
   * another feed to be seen. A search with no needle set also reports
   * complete, since there is nothing to look for.
   */
  BOO_SEARCH_STATUS_COMPLETE = 2,

  BOO_SEARCH_STATUS_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooSearchStatus;

/**
 * Scroll policy applied when a match becomes selected via
 * BOO_SEARCH_OPT_SELECT_NEXT or BOO_SEARCH_OPT_SELECT_PREV.
 *
 * @ingroup search
 */
typedef enum BOO_ENUM_TYPED {
  /** Scroll the viewport so the match is visible, only if it is not
   * already visible. This is the default. */
  BOO_SEARCH_SCROLL_IF_NEEDED = 0,

  /** Never scroll the viewport. */
  BOO_SEARCH_SCROLL_NONE = 1,

  BOO_SEARCH_SCROLL_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooSearchScroll;

/**
 * Data fields readable with boo_search_get(). The output value
 * type is documented per field.
 *
 * All reads reflect the terminal's active screen as of the last feed.
 * When the running application switches to the alternate screen, the
 * next feed switches counts, matches, and selection to that screen's
 * results. Primary screen results, including completed scrollback
 * searches, are retained and restored on the way back.
 *
 * @ingroup search
 */
typedef enum BOO_ENUM_TYPED {
  /** Current search status: BooSearchStatus*. */
  BOO_SEARCH_DATA_STATUS = 0,

  /**
   * The needle this search is looking for: BooString*. The bytes
   * are borrowed from the search and remain valid until the needle is
   * changed or the search is freed. Returns BOO_NO_VALUE when no
   * needle is set.
   */
  BOO_SEARCH_DATA_NEEDLE = 1,

  /**
   * Total matches found so far on the active screen: size_t*. Zero
   * until the first feed.
   */
  BOO_SEARCH_DATA_TOTAL_MATCHES = 2,

  /**
   * Index of the selected match: size_t*. This indexes the newest to
   * oldest ordering of BOO_SEARCH_DATA_MATCHES, where 0 is the
   * newest match, so a "k of n" find bar renders index + 1 of
   * BOO_SEARCH_DATA_TOTAL_MATCHES. Returns BOO_NO_VALUE when
   * nothing is selected.
   */
  BOO_SEARCH_DATA_SELECTED_INDEX = 3,

  /**
   * The selected match: BooSelection*. This is an untracked
   * snapshot with standard BooSelection lifetime rules. Returns
   * BOO_NO_VALUE when nothing is selected.
   */
  BOO_SEARCH_DATA_SELECTED_MATCH = 4,

  /**
   * All matches on the active screen, ordered newest to oldest, from
   * the bottom of the active area up through scrollback:
   * BooSelectionBuffer*. Set ptr to NULL with cap 0 to query the
   * required capacity. An undersized buffer returns
   * BOO_OUT_OF_SPACE with the required capacity in len.
   */
  BOO_SEARCH_DATA_MATCHES = 5,

  /**
   * Matches on the pages covering the viewport, for drawing highlight
   * rectangles: BooSelectionBuffer*. The list is computed during
   * feeds and cached, so it reflects the viewport as of the last
   * feed.
   *
   * Matches are found a page at a time, so the list can include
   * matches slightly outside the visible viewport when they share a
   * page with it. Boo's own renderer behaves the same way.
   * Converting each match to viewport coordinates with
   * boo_terminal_point_from_grid_ref() clips this naturally: skip
   * matches that fail the conversion or whose row is beyond the
   * visible row count.
   */
  BOO_SEARCH_DATA_VIEWPORT_MATCHES = 6,

  /** Current scroll policy: BooSearchScroll*. */
  BOO_SEARCH_DATA_SELECT_SCROLL = 7,

  BOO_SEARCH_DATA_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooSearchData;

/**
 * Options writable with boo_search_set(). The value type, and
 * what a NULL value means, is documented per option.
 *
 * @ingroup search
 */
typedef enum BOO_ENUM_TYPED {
  /**
   * Set the needle to search for: const BooString*. The bytes are
   * copied, so the caller's memory does not need to outlive the call.
   * Matching is byte-exact except ASCII letters, which compare
   * case-insensitively.
   *
   * Changing the needle restarts the search from scratch and drops
   * all results. As an exception, setting a needle equal to the current
   * one (compared the same way as matching) keeps existing results,
   * so find bars can resubmit freely. A NULL or empty value clears
   * the needle and returns the search to idle.
   *
   * Replacing or clearing a needle releases tracked state held
   * within the terminal, so the caller must serialize this with all
   * other access to the same terminal. Returns BOO_INVALID_VALUE
   * after the terminal was freed.
   */
  BOO_SEARCH_OPT_NEEDLE = 0,

  /**
   * Select the next match, moving toward older content: from the
   * bottom of the screen upward into history, the direction a search
   * from the prompt usually wants. Wraps around past the oldest
   * match.
   *
   * The value must be NULL. It is reserved for future use.
   *
   * This catches up with the terminal first, so it is safe to call at
   * any time relative to feeds. The viewport scrolls to the newly
   * selected match according to BOO_SEARCH_OPT_SELECT_SCROLL.
   * This reads the terminal, so the caller must serialize it with all
   * other access to the same terminal. Returns BOO_NO_VALUE when
   * there are no matches.
   */
  BOO_SEARCH_OPT_SELECT_NEXT = 1,

  /**
   * Select the previous match, moving toward newer content, wrapping
   * around past the newest match. Otherwise identical to
   * BOO_SEARCH_OPT_SELECT_NEXT.
   */
  BOO_SEARCH_OPT_SELECT_PREV = 2,

  /**
   * Set the scroll policy applied by the select options: const
   * BooSearchScroll*. The policy persists until changed. A NULL
   * value resets it to BOO_SEARCH_SCROLL_IF_NEEDED. This only
   * modifies search-owned state and never reads the terminal.
   */
  BOO_SEARCH_OPT_SELECT_SCROLL = 3,

  BOO_SEARCH_OPT_MAX_VALUE = BOO_ENUM_MAX_VALUE,
} BooSearchOption;

/**
 * Create a search bound to a terminal.
 *
 * The search borrows the terminal and never frees it. The search and
 * the terminal can be freed in either order; see boo_search_free().
 *
 * The search starts idle with no needle: it reports
 * BOO_SEARCH_STATUS_COMPLETE and finds nothing. Set
 * BOO_SEARCH_OPT_NEEDLE to start searching.
 *
 * Creation is cheap and does not read terminal contents, but it
 * registers the search with the terminal so the two can be freed in
 * any order. The caller must serialize this call with all other
 * access to the same terminal.
 *
 * @param allocator Allocator, or NULL for the default allocator
 * @param out_search Receives the created search handle
 * @param terminal Terminal to bind the search to
 * @return BOO_SUCCESS on success, BOO_INVALID_VALUE if
 *         out_search or terminal is invalid, or BOO_OUT_OF_MEMORY
 *         if allocation fails
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_new(
                                    const BooAllocator* allocator,
                                    BooSearch* out_search,
                                    BooTerminal terminal);

/**
 * Free a search.
 *
 * If the bound terminal is still alive, this releases tracked state
 * the search holds within it, so the caller must serialize this call
 * with all other access to the same terminal. If the terminal was
 * already freed, the search has been detached and this releases only
 * search-owned memory. Passing NULL is allowed and is a no-op.
 *
 * @param search Search handle to free
 *
 * @ingroup search
 */
BOO_API void boo_search_free(BooSearch search);

/**
 * Make a bounded amount of search progress.
 *
 * This only works on data the search has already copied and never
 * reads the terminal, so it is safe to call while another thread
 * modifies the terminal. Call it in a loop while the status is
 * BOO_SEARCH_STATUS_RUNNING. When the status becomes
 * BOO_SEARCH_STATUS_FEED_REQUIRED, call boo_search_feed() to
 * unblock it.
 *
 * @param search Search handle (NULL returns BOO_INVALID_VALUE)
 * @param[out] out_status Receives the status after the tick (may be NULL)
 * @return BOO_SUCCESS on success, or BOO_INVALID_VALUE if
 *         search is NULL or the terminal was freed
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_tick(
                                    BooSearch search,
                                    BooSearchStatus* out_status);

/**
 * Read the terminal to update the search.
 *
 * Each feed catches the search up with the terminal: it reconciles
 * the tracked screens against the live ones, re-scans the active
 * area, refreshes the viewport match list, gives the scrollback
 * searcher its next chunk of data, and prunes results that scrollback
 * eviction invalidated. Feeding is also the only way the search
 * learns about terminal changes, so keep feeding periodically while
 * the search is in use, even after it reports complete.
 *
 * This reads the terminal, so the caller must serialize it with all
 * other access to the same terminal. Each call does a bounded amount
 * of work so that any caller-held terminal lock is held only briefly.
 *
 * @param search Search handle (NULL returns BOO_INVALID_VALUE)
 * @return BOO_SUCCESS on success, or BOO_INVALID_VALUE if
 *         search is NULL or the terminal was freed
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_feed(BooSearch search);

/**
 * Feed and tick until the search is caught up with the terminal.
 *
 * This is a blocking convenience for one-shot and single-threaded
 * embedders. It always performs at least one feed, so it also picks
 * up any terminal changes since the last feed, then loops until the
 * status is BOO_SEARCH_STATUS_COMPLETE. Searching a large
 * scrollback can take a while, so interactive embedders should drive
 * boo_search_tick() and boo_search_feed() themselves.
 *
 * This reads the terminal for the entire call, so the caller must
 * serialize it with all other access to the same terminal.
 *
 * @param search Search handle (NULL returns BOO_INVALID_VALUE)
 * @return BOO_SUCCESS on success, or BOO_INVALID_VALUE if
 *         search is NULL or the terminal was freed
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_run(BooSearch search);

/**
 * Write an option to a search.
 *
 * The value type, and what a NULL value means, depends on the option
 * and is documented by BooSearchOption. The needle and select
 * options touch the terminal, so the caller must serialize those
 * calls with all other access to the same terminal.
 * BOO_SEARCH_OPT_SELECT_SCROLL only modifies search-owned state.
 *
 * @param search Search handle (NULL returns BOO_INVALID_VALUE)
 * @param option Option to write
 * @param value Pointer to the input value for the option. The meaning
 *              of NULL is documented per option.
 * @return BOO_SUCCESS on success, BOO_NO_VALUE if a select
 *         option found no matches, BOO_OUT_OF_MEMORY if
 *         allocation fails, or BOO_INVALID_VALUE if search,
 *         option, or value is invalid or the option needs a terminal
 *         that was already freed
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_set(
                                    BooSearch search,
                                    BooSearchOption option,
                                    const void* value);

/**
 * Read a data field from a search.
 *
 * The output value type depends on data and is documented by
 * BooSearchData. This never reads the terminal, so it is safe to
 * call while another thread modifies the terminal. Returned
 * selections are untracked snapshots with standard BooSelection
 * lifetime rules.
 *
 * @param search Search handle (NULL returns BOO_INVALID_VALUE)
 * @param data Data field to read
 * @param value Output pointer whose type depends on data
 * @return BOO_SUCCESS on success, BOO_NO_VALUE if the
 *         requested data has no value, BOO_OUT_OF_SPACE if a
 *         provided BooSelectionBuffer is too small (required
 *         capacity in its len), BOO_OUT_OF_MEMORY if collecting
 *         viewport matches fails, or BOO_INVALID_VALUE if search,
 *         data, or value is invalid
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_get(
                                    BooSearch search,
                                    BooSearchData data,
                                    void* value);

/**
 * Read multiple data fields from a search in a single call.
 *
 * This is an optimization over calling boo_search_get() multiple
 * times. Each entry in values must point to storage of the type
 * documented by the corresponding BooSearchData key.
 *
 * If any individual read fails, the function returns that error and
 * writes the index of the failing key to out_written when out_written
 * is non-NULL. Earlier keys have already been written. On success,
 * out_written receives count when non-NULL. A too-small
 * BooSelectionBuffer stops the batch with BOO_OUT_OF_SPACE at
 * that key's index with the required capacity in its len, so order
 * buffer-valued keys after scalar keys.
 *
 * @param search Search handle (NULL returns BOO_INVALID_VALUE)
 * @param count Number of data fields to read
 * @param keys Data fields to read (must not be NULL)
 * @param values Output pointers corresponding to keys (must not be NULL)
 * @param out_written Optional number of fields read, or failing index
 *                    on error
 * @return BOO_SUCCESS on success, or the first failing read's
 *         result
 *
 * @ingroup search
 */
BOO_API BooResult boo_search_get_multi(
                                    BooSearch search,
                                    size_t count,
                                    const BooSearchData* keys,
                                    void** values,
                                    size_t* out_written);

/** @} */

#ifdef __cplusplus
}
#endif

#endif /* BOO_VT_SEARCH_H */
