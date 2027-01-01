#if os(macOS)
import AppKit
import BooKit

/// What the settings page reads and writes: Boo's options and the config file.
@MainActor
final class BooSettingsStore: ObservableObject {
    static let shared = BooSettingsStore()

    struct Binding: Identifiable {
        let trigger: String
        let action: String
        var id: String { trigger + "=" + action }
    }

    @Published var section = BooSettingsSection.appearance
    @Published private(set) var text = ""
    @Published private(set) var errors: [String: String] = [:]
    @Published private(set) var options: [BooOption] = []
    @Published private(set) var bindings: [Binding] = []
    /// Bumped when a tab becomes the settings tab, so its window redraws.
    @Published var tabs = 0

    private(set) var themes: [String] = []
    private(set) var fonts: [String] = []
    private var byKey: [String: BooOption] = [:]

    private var file: URL? {
        let path = ProcessInfo.processInfo.environment["BOO_CONFIG_PATH"]
            ?? Boo.AllocatedString(boo_config_open_path()).string
        return path.isEmpty ? nil : URL(fileURLWithPath: path)
    }

    /// Reads everything again, as the file may have been edited by hand.
    func load() {
        text = file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        errors = [:]
        if options.isEmpty {
            options = BooOption.parse(Self.boo(["+show-config", "--default", "--docs"]).output)
            byKey = Dictionary(uniqueKeysWithValues: options.map { ($0.key, $0) })
            themes = Self.boo(["+list-themes", "--plain"]).output.components(separatedBy: "\n")
                .compactMap { line in
                    // "Nord (resources)": the place it was found is not part of the name.
                    let name = line.range(of: " (", options: .backwards).map { String(line[..<$0.lowerBound]) } ?? line
                    return name.isEmpty ? nil : name
                }
            let manager = NSFontManager.shared
            fonts = manager.availableFontFamilies.filter {
                NSFont(name: manager.availableMembers(ofFontFamily: $0)?.first?.first as? String ?? "", size: 12)?.isFixedPitch == true
            }
        }
        loadBindings()
    }

    func option(_ key: String) -> BooOption? { byKey[key] }

    private func entries(_ key: String) -> [String] {
        text.components(separatedBy: "\n").compactMap(BooConfigFile.entry).filter { $0.key == key }.map(\.value)
    }

    func isSet(_ key: String) -> Bool { !entries(key).isEmpty }

    func value(_ key: String) -> String {
        let entries = entries(key)
        return (key == "font-family" ? entries.first : entries.last) ?? byKey[key]?.defaultValue ?? ""
    }

    /// Keys holding a list. One field cannot edit them without dropping entries.
    func isList(_ key: String) -> Bool {
        let lists: Set = [
            "keybind", "palette", "env", "config-file", "command-palette-entry", "link", "font-codepoint-map",
            "font-feature", "font-variation", "font-variation-bold", "font-variation-italic",
            "font-variation-bold-italic", "custom-shader", "key-remap", "font-family-bold",
            "font-family-italic", "font-family-bold-italic",
        ]
        return lists.contains(key) || (key != "font-family" && entries(key).count > 1)
    }

    /// Sets `key`, or resets it with nil.
    func set(_ key: String, _ value: String?) {
        let new = key == "theme"
            ? BooConfigFile.theme(value, in: text)
            : BooConfigFile.setting(key, to: value, in: text)
        save(new, error: key)
    }

    /// Moves an action to another shortcut.
    func rebind(_ binding: Binding, to trigger: String) {
        let trigger = trigger.trimmingCharacters(in: .whitespaces)
        guard !trigger.isEmpty, trigger != binding.trigger else { return }

        var new = text
        for old in [binding.trigger, trigger] {
            new = BooConfigFile.setting("keybind", to: nil, in: new, prefix: old + "=")
        }
        let defaults = Self.bindings(Self.boo(["+list-keybinds", "--default"]).output)
        if defaults.contains(where: { $0.trigger == binding.trigger }) {
            new = BooConfigFile.setting("keybind", to: binding.trigger + "=unbind", in: new, prefix: binding.trigger + "=")
        }
        new = BooConfigFile.setting("keybind", to: trigger + "=" + binding.action, in: new, prefix: trigger + "=")
        save(new, error: binding.id)
        loadBindings()
    }

    /// Writes `new` and reloads, unless it brings an error that the file did not have.
    private func save(_ new: String, error key: String) {
        guard let file, new != text else { return }
        errors[key] = nil
        let problems = Self.problems(new, beside: file).subtracting(Self.problems(text, beside: file))
        guard problems.isEmpty else {
            errors[key] = problems.sorted().joined(separator: "\n")
            return
        }
        do {
            try BooConfigFile.write(new, to: file)
        } catch {
            errors[key] = error.localizedDescription
            return
        }
        text = new
        (NSApp.delegate as? AppDelegate)?.boo.reloadConfig()
    }

    private func loadBindings() {
        bindings = Self.bindings(Self.boo(["+list-keybinds"]).output).sorted { $0.action < $1.action }
    }

    private static func bindings(_ output: String) -> [Binding] {
        output.components(separatedBy: "\n").compactMap { line in
            guard let entry = BooConfigFile.entry(line), entry.key == "keybind",
                  let binding = BooConfigFile.trigger(entry.value) else { return nil }
            return Binding(trigger: binding.trigger, action: binding.action)
        }
    }

    /// Boo's complaints about `text`, without file names and line numbers.
    private static func problems(_ text: String, beside file: URL) -> Set<String> {
        // Beside the real file, so that relative includes resolve the same way.
        let copy = file.resolvingSymlinksInPath().deletingLastPathComponent()
            .appendingPathComponent(".boo-check-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: copy) }
        guard (try? Data(text.utf8).write(to: copy)) != nil else { return ["Could not check the file"] }
        let result = boo(["+validate-config", "--config-file=" + copy.path])
        guard result.status != 0 else { return [] }
        return Set(result.output.components(separatedBy: "\n").filter { !$0.isEmpty }.map {
            $0.replacingOccurrences(of: #"^.*?:\d+:"#, with: "", options: .regularExpression)
        })
    }

    /// Runs one of Boo's own command line actions.
    private static func boo(_ arguments: [String]) -> (status: Int32, output: String) {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = Bundle.main.executableURL
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        guard (try? process.run()) != nil else { return (1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }
}
#endif
