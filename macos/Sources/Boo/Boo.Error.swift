extension Boo {
    /// Possible errors from internal Boo calls.
    enum Error: Swift.Error, CustomLocalizedStringResourceConvertible {
        case apiFailed

        var localizedStringResource: LocalizedStringResource {
            switch self {
            case .apiFailed: return "libboo API call failed"
            }
        }
    }
}
