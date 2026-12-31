import Foundation

extension UserDefaults {
    static var booSuite: String? {
        #if DEBUG
        ProcessInfo.processInfo.environment["BOO_USER_DEFAULTS_SUITE"]
        #else
        nil
        #endif
    }

    static var boo: UserDefaults {
        booSuite.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }
}
