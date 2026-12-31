import os
import SwiftUI
import BooKit

// MARK: C Extensions

extension Boo {
    // The user notification category identifier
    static let userNotificationCategory = "ca.aliz.boo.userNotification"

    // The user notification "Show" action
    static let userNotificationActionShow = "ca.aliz.boo.userNotification.Show"
}

// MARK: Build Info

extension Boo {
    struct Info {
        var mode: boo_build_mode_e
        var version: String
    }

    static var info: Info {
        let raw = boo_info()
        let version = NSString(
            bytes: raw.version,
            length: Int(raw.version_len),
            encoding: NSUTF8StringEncoding
        ) ?? "unknown"

        return Info(mode: raw.build_mode, version: String(version))
    }
}

// MARK: General Helpers

extension Boo {
    enum LaunchSource: String {
        case cli
        case app
        case zig_run
    }

    /// Returns the mechanism that launched the app. This is based on an env var so
    /// its up to the env var being set in the correct circumstance.
    static var launchSource: LaunchSource {
        guard let envValue = ProcessInfo.processInfo.environment["BOO_MAC_LAUNCH_SOURCE"] else {
            // We default to the CLI because the app bundle always sets the
            // source. If its unset we assume we're in a CLI environment.
            return .cli
        }

        // If the env var is set but its unknown then we default back to the app.
        return LaunchSource(rawValue: envValue) ?? .app
    }
}

// MARK: Swift Types for C Types

extension Boo {
    class AllocatedString {
        private let cString: boo_string_s

        init(_ c: boo_string_s) {
            self.cString = c
        }

        var string: String {
            guard let ptr = cString.ptr else { return "" }
            let data = Data(bytes: ptr, count: Int(cString.len))
            return String(data: data, encoding: .utf8) ?? ""
        }

        deinit {
            boo_string_free(cString)
        }
    }
}

extension Boo {
    enum SetFloatWIndow {
        case on
        case off
        case toggle

        static func from(_ c: boo_action_float_window_e) -> Self? {
            switch c {
            case BOO_FLOAT_WINDOW_ON:
                return .on

            case BOO_FLOAT_WINDOW_OFF:
                return .off

            case BOO_FLOAT_WINDOW_TOGGLE:
                return .toggle

            default:
                return nil
            }
        }
    }

    enum SetSecureInput {
        case on
        case off
        case toggle

        static func from(_ c: boo_action_secure_input_e) -> Self? {
            switch c {
            case BOO_SECURE_INPUT_ON:
                return .on

            case BOO_SECURE_INPUT_OFF:
                return .off

            case BOO_SECURE_INPUT_TOGGLE:
                return .toggle

            default:
                return nil
            }
        }
    }

    /// An enum that is used for the directions that a split focus event can change.
    enum SplitFocusDirection {
        case previous, next, up, down, left, right

        /// Initialize from a Boo API enum.
        static func from(direction: boo_action_goto_split_e) -> Self? {
            switch direction {
            case BOO_GOTO_SPLIT_PREVIOUS:
                return .previous

            case BOO_GOTO_SPLIT_NEXT:
                return .next

            case BOO_GOTO_SPLIT_UP:
                return .up

            case BOO_GOTO_SPLIT_DOWN:
                return .down

            case BOO_GOTO_SPLIT_LEFT:
                return .left

            case BOO_GOTO_SPLIT_RIGHT:
                return .right

            default:
                return nil
            }
        }

        func toNative() -> boo_action_goto_split_e {
            switch self {
            case .previous:
                return BOO_GOTO_SPLIT_PREVIOUS

            case .next:
                return BOO_GOTO_SPLIT_NEXT

            case .up:
                return BOO_GOTO_SPLIT_UP

            case .down:
                return BOO_GOTO_SPLIT_DOWN

            case .left:
                return BOO_GOTO_SPLIT_LEFT

            case .right:
                return BOO_GOTO_SPLIT_RIGHT
            }
        }
    }

    /// Enum used for resizing splits. This is the direction the split divider will move.
    enum SplitResizeDirection {
        case up, down, left, right

        static func from(direction: boo_action_resize_split_direction_e) -> Self? {
            switch direction {
            case BOO_RESIZE_SPLIT_UP:
                return .up
            case BOO_RESIZE_SPLIT_DOWN:
                return .down
            case BOO_RESIZE_SPLIT_LEFT:
                return .left
            case BOO_RESIZE_SPLIT_RIGHT:
                return .right
            default:
                return nil
            }
        }

        func toNative() -> boo_action_resize_split_direction_e {
            switch self {
            case .up:
                return BOO_RESIZE_SPLIT_UP
            case .down:
                return BOO_RESIZE_SPLIT_DOWN
            case .left:
                return BOO_RESIZE_SPLIT_LEFT
            case .right:
                return BOO_RESIZE_SPLIT_RIGHT
            }
        }
    }
}

// MARK: SplitFocusDirection Extensions

extension Boo.SplitFocusDirection {
    /// Convert to a SplitTree.FocusDirection for the given ViewType.
    func toSplitTreeFocusDirection<ViewType>() -> SplitTree<ViewType>.FocusDirection {
        switch self {
        case .previous:
            return .previous

        case .next:
            return .next

        case .up:
            return .spatial(.up)

        case .down:
            return .spatial(.down)

        case .left:
            return .spatial(.left)

        case .right:
            return .spatial(.right)
        }
    }
}

extension Boo {
    /// One representation of clipboard contents. The data is binary-safe;
    /// textual consumers use `string`.
    struct ClipboardContent {
        let mime: String
        let data: Data

        /// The data as text, if it is valid UTF-8.
        var string: String? { String(data: data, encoding: .utf8) }

        static func from(content: boo_clipboard_content_s) -> ClipboardContent? {
            guard let mimePtr = content.mime,
                  let dataPtr = content.data else {
                return nil
            }

            let data: Data = if content.len > 0 {
                Data(bytes: dataPtr, count: content.len)
            } else {
                Data()
            }

            return ClipboardContent(
                mime: String(cString: mimePtr),
                data: data
            )
        }
    }

    /// Enum for the macos-window-buttons config option
    enum MacOSWindowButtons: String {
        case visible
        case hidden
    }

    /// Enum for the macos-titlebar-proxy-icon config option
    enum MacOSTitlebarProxyIcon: String {
        case visible
        case hidden
    }

    /// Enum for auto-update-channel config option
    enum AutoUpdateChannel: String {
        case tip
        case stable
    }
}

// MARK: Surface Notification

extension Notification.Name {
    /// Configuration change. If the object is nil then it is app-wide. Otherwise its surface-specific.
    static let booConfigDidChange = Notification.Name("ca.aliz.boo.configDidChange")
    static let BooConfigChangeKey = booConfigDidChange.rawValue

    /// Color change. Object is the surface changing.
    static let booColorDidChange = Notification.Name("ca.aliz.boo.booColorDidChange")
    static let BooColorChangeKey = booColorDidChange.rawValue

    /// Goto tab. Has tab index in the userinfo.
    static let booMoveTab = Notification.Name("ca.aliz.boo.moveTab")
    static let BooMoveTabKey = booMoveTab.rawValue

    /// Close tab
    static let booCloseTab = Notification.Name("ca.aliz.boo.closeTab")

    /// Close other tabs
    static let booCloseOtherTabs = Notification.Name("ca.aliz.boo.closeOtherTabs")

    /// Close tabs to the right of the focused tab
    static let booCloseTabsOnTheRight = Notification.Name("ca.aliz.boo.closeTabsOnTheRight")

    /// Close window
    static let booCloseWindow = Notification.Name("ca.aliz.boo.closeWindow")

    /// Resize the window to a default size.
    static let booResetWindowSize = Notification.Name("ca.aliz.boo.resetWindowSize")

    /// Ring the bell
    static let booBellDidRing = Notification.Name("ca.aliz.boo.booBellDidRing")

    /// The active selection changed
    static let booSelectionDidChange = Notification.Name("ca.aliz.boo.booSelectionDidChange")

    /// Readonly mode changed
    static let booDidChangeReadonly = Notification.Name("ca.aliz.boo.didChangeReadonly")
    static let ReadonlyKey = booDidChangeReadonly.rawValue + ".readonly"
    static let booCommandPaletteDidToggle = Notification.Name("ca.aliz.boo.commandPaletteDidToggle")

    /// Toggle maximize of current window
    static let booMaximizeDidToggle = Notification.Name("ca.aliz.boo.maximizeDidToggle")

    /// Notification sent when scrollbar updates
    static let booDidUpdateScrollbar = Notification.Name("ca.aliz.boo.didUpdateScrollbar")
    static let ScrollbarKey = booDidUpdateScrollbar.rawValue + ".scrollbar"

    /// Focus the search field
    static let booSearchFocus = Notification.Name("ca.aliz.boo.searchFocus")
}

// NOTE: I am moving all of these to Notification.Name extensions over time. This
// namespace was the old namespace.
extension Boo.Notification {
    /// Used to pass a configuration along when creating a new tab/window/split.
    static let NewSurfaceConfigKey = "ca.aliz.boo.newSurfaceConfig"

    /// Posted when a new split is requested. The sending object will be the surface that had focus. The
    /// userdata has one key "direction" with the direction to split to.
    static let booNewSplit = Notification.Name("ca.aliz.boo.newSplit")

    /// Close the calling surface.
    static let booCloseSurface = Notification.Name("ca.aliz.boo.closeSurface")

    /// Focus previous/next split. Has a SplitFocusDirection in the userinfo.
    static let booFocusSplit = Notification.Name("ca.aliz.boo.focusSplit")
    static let SplitDirectionKey = booFocusSplit.rawValue

    /// Goto tab. Has tab index in the userinfo.
    static let booGotoTab = Notification.Name("ca.aliz.boo.gotoTab")
    static let GotoTabKey = booGotoTab.rawValue

    /// New tab. Has base surface config requested in userinfo.
    static let booNewTab = Notification.Name("ca.aliz.boo.newTab")

    /// New window. Has base surface config requested in userinfo.
    static let booNewWindow = Notification.Name("ca.aliz.boo.newWindow")

    /// Present terminal. Bring the surface's window to focus without activating the app.
    static let booPresentTerminal = Notification.Name("ca.aliz.boo.presentTerminal")

    /// Toggle fullscreen of current window
    static let booToggleFullscreen = Notification.Name("ca.aliz.boo.toggleFullscreen")
    static let FullscreenModeKey = booToggleFullscreen.rawValue

    /// Notification sent to toggle split maximize/unmaximize.
    static let didToggleSplitZoom = Notification.Name("ca.aliz.boo.didToggleSplitZoom")

    /// Notification
    static let didReceiveInitialWindowFrame = Notification.Name("ca.aliz.boo.didReceiveInitialWindowFrame")
    static let FrameKey = "ca.aliz.boo.frame"

    /// Notification to render the inspector for a surface
    static let inspectorNeedsDisplay = Notification.Name("ca.aliz.boo.inspectorNeedsDisplay")

    /// Notification to show/hide the inspector
    static let didControlInspector = Notification.Name("ca.aliz.boo.didControlInspector")

    /// Notification sent to the active split view to resize the split.
    static let didResizeSplit = Notification.Name("ca.aliz.boo.didResizeSplit")
    static let ResizeSplitDirectionKey = didResizeSplit.rawValue + ".direction"
    static let ResizeSplitAmountKey = didResizeSplit.rawValue + ".amount"

    /// Notification sent to the split root to equalize split sizes
    static let didEqualizeSplits = Notification.Name("ca.aliz.boo.didEqualizeSplits")

    /// Notification that renderer health changed
    static let didUpdateRendererHealth = Notification.Name("ca.aliz.boo.didUpdateRendererHealth")

    /// Notifications related to key sequences
    static let didContinueKeySequence = Notification.Name("ca.aliz.boo.didContinueKeySequence")
    static let didEndKeySequence = Notification.Name("ca.aliz.boo.didEndKeySequence")
    static let KeySequenceKey = didContinueKeySequence.rawValue + ".key"

    /// Notifications related to key tables
    static let didChangeKeyTable = Notification.Name("ca.aliz.boo.didChangeKeyTable")
    static let KeyTableKey = didChangeKeyTable.rawValue + ".action"
}

// Make the input enum hashable.
extension boo_input_key_e: @retroactive Hashable {}
