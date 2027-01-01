import Foundation

/// Reading and editing the config file one line at a time, so comments and order survive.
enum BooConfigFile {
    /// The key and value of a line, or nil for blanks, comments and anything else.
    static func entry(_ line: String) -> (key: String, value: String)? {
        let line = line.trimmingCharacters(in: .whitespaces)
        guard !line.hasPrefix("#"), let equals = line.firstIndex(of: "=") else { return nil }
        let key = line[..<equals].trimmingCharacters(in: .whitespaces)
        var value = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
        if value.count > 1, value.hasPrefix("\""), value.hasSuffix("\"") { value = String(value.dropFirst().dropLast()) }
        return (key, value)
    }

    /// The trigger of a `keybind` value. A trigger may itself be `=`, as in `super+==increase_font_size:1`.
    static func trigger(_ binding: String) -> (trigger: String, action: String)? {
        var previous: Character = "+"
        for index in binding.indices {
            if binding[index] == "=" && previous != "+" {
                return (String(binding[..<index]), String(binding[binding.index(after: index)...]))
            }
            previous = binding[index]
        }
        return nil
    }

    /// `text` with `key` set to `value`, or with its lines removed when `value` is nil.
    ///
    /// For keys that repeat, `prefix` picks the one entry to change (`3=` in `palette`). Without
    /// it the last line wins, as it does in Boo, except for `font-family`, where the first is the
    /// main font and the rest are fallbacks to keep.
    static func setting(_ key: String, to value: String?, in text: String, prefix: String? = nil) -> String {
        var lines = text.components(separatedBy: "\n")
        let matches = lines.indices.filter {
            guard let entry = entry(lines[$0]), entry.key == key else { return false }
            return prefix.map { entry.value.hasPrefix($0) } ?? true
        }

        // A value is one line, whatever was pasted into the field.
        let line = value.map { "\(key) = \($0.components(separatedBy: .newlines).joined())" }

        guard let line, let target = key == "font-family" ? matches.first : matches.last else {
            if let line {
                if lines.last == "" { lines.removeLast() }
                lines += [line, ""]
            } else {
                for index in matches.reversed() { lines.remove(at: index) }
            }
            return lines.joined(separator: "\n")
        }

        lines[target] = line
        if key != "font-family" {
            for index in matches.reversed() where index != target { lines.remove(at: index) }
        }
        return lines.joined(separator: "\n")
    }

    private static let colorKeys: Set = [
        "background", "foreground", "cursor-color", "cursor-text",
        "selection-foreground", "selection-background", "bold-color", "palette",
    ]
    private static let shelved = "#boo-theme# "

    /// Colors written in the file override any theme, so choosing one comments them out,
    /// and going back to no theme restores them.
    static func theme(_ name: String?, in text: String) -> String {
        let lines = text.components(separatedBy: "\n").map { line in
            if name == nil {
                return line.hasPrefix(shelved) ? String(line.dropFirst(shelved.count)) : line
            }
            guard let key = entry(line)?.key, colorKeys.contains(key) else { return line }
            return shelved + line
        }
        return setting("theme", to: name, in: lines.joined(separator: "\n"))
    }

    /// Replaces the file's contents, writing through a symlink and keeping the permissions.
    static func write(_ text: String, to file: URL) throws {
        let target = file.resolvingSymlinksInPath()
        let permissions = try? FileManager.default.attributesOfItem(atPath: target.path)[.posixPermissions]
        try Data(text.utf8).write(to: target, options: .atomic)
        if let permissions {
            try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: target.path)
        }
    }
}

/// One option as Boo describes it: its default and help text.
struct BooOption: Identifiable {
    let key: String
    let defaultValue: String
    let help: String

    var id: String { key }

    /// The values the help text offers, when it lists them.
    var choices: [String] {
        guard let start = help.range(of: "Valid values")?.upperBound ??
            help.range(of: "Available values")?.upperBound else { return [] }
        return help[start...].components(separatedBy: "\n").compactMap { line in
            let line = line.trimmingCharacters(in: .whitespaces)
            guard line.range(of: #"^\* +`[^`]+`"#, options: .regularExpression) != nil else { return nil }
            return line.split(separator: "`").dropFirst().first.map(String.init)
        }
    }

    /// Parses `boo +show-config --default --docs`: a comment block, then the option it documents.
    static func parse(_ output: String) -> [BooOption] {
        var help: [String] = []
        var options: [BooOption] = []
        var seen = Set<String>()
        for line in output.components(separatedBy: "\n") {
            if line.hasPrefix("#") {
                help.append(String(line.dropFirst(line.hasPrefix("# ") ? 2 : 1)))
            } else if let entry = BooConfigFile.entry(line) {
                if seen.insert(entry.key).inserted {
                    options.append(BooOption(
                        key: entry.key, defaultValue: entry.value, help: help.joined(separator: "\n")))
                }
                help = []
            }
        }
        return options
    }
}
