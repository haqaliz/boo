#if os(macOS)
import Foundation

/// Diff stats and the open pull request of a repository folder, fetched in the background
/// and cached so the sidebar never waits.
final class BooRepoStatus {
    static let shared = BooRepoStatus()

    struct Diff: Equatable {
        let added: Int
        let removed: Int
    }

    struct PullRequest: Equatable {
        let number: Int
        let url: URL
    }

    enum Remote: Equatable {
        case github
        case azure(organization: String, project: String, repository: String)
    }

    private struct Entry<Value> {
        var value: Value?
        var fetched = Date.distantPast
        var running = false
    }

    // Both are only touched on the main thread.
    private var diffs: [String: Entry<Diff>] = [:]
    private var pulls: [String: Entry<PullRequest>] = [:]

    func diff(in directory: String) -> Diff? {
        refresh(\.diffs, key: directory, maxAge: 5) { Self.fetchDiff(directory) }
    }

    func pullRequest(in directory: String, branch: String) -> PullRequest? {
        refresh(\.pulls, key: directory + "\n" + branch, maxAge: 120) {
            Self.fetchPullRequest(directory, branch: branch)
        }
    }

    private func refresh<Value: Equatable>(
        _ cache: ReferenceWritableKeyPath<BooRepoStatus, [String: Entry<Value>]>,
        key: String, maxAge: TimeInterval, fetch: @escaping () -> Value?
    ) -> Value? {
        var entry = self[keyPath: cache][key] ?? Entry()
        if !entry.running && Date().timeIntervalSince(entry.fetched) > maxAge {
            entry.running = true
            self[keyPath: cache][key] = entry
            DispatchQueue.global(qos: .utility).async {
                let value = fetch()
                DispatchQueue.main.async {
                    let changed = self[keyPath: cache][key]?.value != value
                    self[keyPath: cache][key] = Entry(value: value, fetched: Date())
                    if changed { BooStore.shared.revision += 1 }
                }
            }
        }
        return entry.value
    }

    // MARK: Fetching

    /// Uncommitted changes to tracked files. The repository's own config must not be able to
    /// run programs just because a tab is sitting in it, hence the overrides.
    private static func fetchDiff(_ directory: String) -> Diff? {
        run("git", ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null",
                    "diff", "--no-ext-diff", "--no-textconv", "--shortstat", "HEAD"], in: directory)
            .flatMap(parseShortstat)
    }

    static func parseShortstat(_ text: String) -> Diff? {
        func count(_ word: String) -> Int {
            for part in text.split(separator: ",") where part.contains(word) {
                return Int(part.split(separator: " ").first ?? "") ?? 0
            }
            return 0
        }
        let diff = Diff(added: count("insertion"), removed: count("deletion"))
        return diff.added + diff.removed > 0 ? diff : nil
    }

    static func parseRemote(_ text: String) -> Remote? {
        var url = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // scp-like "git@host:path" becomes "ssh://git@host/path".
        if !url.contains("://"), let colon = url.firstIndex(of: ":") {
            url.replaceSubrange(colon...colon, with: "/")
            url = "ssh://" + url
        }
        guard let parts = URLComponents(string: url), let host = parts.host else { return nil }
        var path = parts.path.split(separator: "/").map(String.init)
        switch host {
        case "github.com":
            return .github
        case "ssh.dev.azure.com":
            guard path.count == 4, path[0] == "v3" else { return nil }
            return .azure(organization: path[1], project: path[2], repository: path[3])
        case "dev.azure.com":
            guard path.count == 4, path[2] == "_git" else { return nil }
            return .azure(organization: path[0], project: path[1], repository: path[3])
        default:
            guard host.hasSuffix(".visualstudio.com") else { return nil }
            if path.first == "DefaultCollection" { path.removeFirst() }
            guard path.count == 3, path[1] == "_git" else { return nil }
            return .azure(organization: String(host.dropLast(".visualstudio.com".count)),
                          project: path[0], repository: path[2])
        }
    }

    private static func fetchPullRequest(_ directory: String, branch: String) -> PullRequest? {
        guard !branch.hasPrefix("-"),
              let origin = run("git", ["remote", "get-url", "origin"], in: directory),
              let remote = parseRemote(origin) else { return nil }
        func json(_ text: String?) -> Any? {
            text.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) }
        }
        switch remote {
        case .github:
            // Name the repository: with an `upstream` remote, gh would otherwise look there.
            let found = json(run("gh", ["pr", "list", "--repo", origin.trimmingCharacters(in: .whitespacesAndNewlines),
                                        "--head", branch, "--state", "open", "--limit", "1",
                                        "--json", "number,url"], in: directory))
            guard let pr = (found as? [[String: Any]])?.first,
                  let number = pr["number"] as? Int,
                  let url = (pr["url"] as? String).flatMap(URL.init(string:)), url.scheme == "https"
            else { return nil }
            return PullRequest(number: number, url: url)

        case let .azure(organization, project, repository):
            let found = json(run("az", [
                "repos", "pr", "list", "--organization", "https://dev.azure.com/\(organization)",
                "--project", project, "--repository", repository, "--source-branch", branch,
                "--status", "active", "--top", "1", "--output", "json",
            ], in: directory))
            guard let number = (found as? [[String: Any]])?.first?["pullRequestId"] as? Int else { return nil }
            var url = URL(string: "https://dev.azure.com")!
            for part in [organization, project, "_git", repository, "pullrequest", String(number)] {
                url.appendPathComponent(part)
            }
            return PullRequest(number: number, url: url)
        }
    }

    /// Runs a command-line tool and returns its output, or nil if it is missing or fails.
    private static func run(_ tool: String, _ arguments: [String], in directory: String) -> String? {
        // An app launched from Finder has a minimal PATH, so look where the tools are installed.
        let path = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]
        guard let executable = path.map({ $0 + "/" + tool }).first(where: FileManager.default.isExecutableFile)
        else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = path.joined(separator: ":")
        // Never take git's index lock from under the user, and never wait at a prompt.
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_TERMINAL_PROMPT"] = "0"
        environment["GH_PROMPT_DISABLED"] = "1"
        process.environment = environment
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let timeout = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: timeout)
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeout.cancel()
        return process.terminationStatus == 0 ? String(data: data, encoding: .utf8) : nil
    }
}
#endif
