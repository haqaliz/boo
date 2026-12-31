import BooKit

extension FullscreenMode {
    /// Initialize from a Boo fullscreen action.
    static func from(boo: boo_action_fullscreen_e) -> Self? {
        return switch boo {
        case BOO_FULLSCREEN_NATIVE:
                .native

        case BOO_FULLSCREEN_MACOS_NON_NATIVE:
                .nonNative

        case BOO_FULLSCREEN_MACOS_NON_NATIVE_VISIBLE_MENU:
                .nonNativeVisibleMenu

        case BOO_FULLSCREEN_MACOS_NON_NATIVE_PADDED_NOTCH:
                .nonNativePaddedNotch

        default:
            nil
        }
    }
}
