import Foundation
import Testing
@testable import Boo

struct BooTabsTests {
    @Test func resumeNamesTheConversationOnlyWhenItIsAUUID() {
        let id = "3f2b8c1e-1111-4222-8333-944455556666"
        #expect(BooPaneSession.resumeCommand(executable: "/x/claude", claudeSession: id) == "claude --resume \(id)")
        #expect(BooPaneSession.resumeCommand(executable: "/x/claude", claudeSession: "a; rm -rf x") == "claude --continue")
    }

    @Test func profileRulesMayNameAConfigInsteadOfAColor() throws {
        let rules = try JSONDecoder().decode([BooProfile].self, from: Data(#"[{"folder":"/p","config":"~/p.conf"}]"#.utf8))
        #expect(rules.first?.config == "~/p.conf")
        #expect(rules.first?.tabColor == nil)
    }

    @Test func paneLayoutsKeepTheirOrderWhenGivenCommands() {
        let layout = BooPaneLayout.split(
            sideBySide: true,
            first: .split(sideBySide: false, first: .pane(directory: "/a", command: ""), second: .pane(directory: "/b", command: "")),
            second: .pane(directory: "/c", command: ""))
        let filled = layout.with(commands: ["1", "2", "3"])
        #expect(filled.panes.map(\.directory) == ["/a", "/b", "/c"])
        #expect(filled.panes.map(\.command) == ["1", "2", "3"])
    }

    @Test func worktreeBranchesCannotSmuggleShellText() {
        #expect(BooWorktree.isValid(branch: "feat/thing_2.0"))
        for bad in ["", "-x", "a b", "a;rm", "a$(x)", "../a", "a/"] {
            #expect(!BooWorktree.isValid(branch: bad), "\(bad)")
        }
        #expect(BooWorktree.command(repository: "/r/app", branch: "feat/x").contains("/r/app-worktrees/feat-x"))
    }

    @Test func snippetsFillParametersAndCannotPressReturn() {
        let snippet = BooSnippet(name: "n", command: "git checkout {branch} && echo ${HOME} {branch} {remote}")
        #expect(snippet.parameters == ["branch", "remote"])
        #expect(snippet.text(["branch": "a\nrm -rf x\u{1b}", "remote": "o"]) == "git checkout arm -rf x && echo ${HOME} arm -rf x o")
        #expect(BooSnippet(name: "n", command: "ls\n").text([:]) == "ls")
    }

    @Test func profilesMatchFoldersAndSSHHosts() {
        let folder = BooProfile(folder: "/w/prod", color: "Red")
        #expect(folder.matches(folder: "/w/prod/api", host: nil))
        #expect(!folder.matches(folder: "/w/production", host: nil))
        #expect(folder.tabColor == .red)
        #expect(BooProfile(host: "prod-*", color: "red").matches(folder: "/", host: "prod-1"))
        #expect(BooProfile.sshHost(["/usr/bin/ssh", "-p", "22", "-v", "root@prod-1"]) == "prod-1")
        #expect(BooProfile.sshHost(["ssh", "-p22", "-i", "key", "ssh://me@h:2200"]) == "h")
        #expect(BooProfile.sshHost(["scp", "a", "b"]) == nil)
        #expect(BooProfile.arguments(of: Int(ProcessInfo.processInfo.processIdentifier)).isEmpty == false)
    }

    @Test func outputFilterSkipsBlankLinesAndKeepsTheNewest() {
        #expect(BooOutputFilter.lines("a\r\n\n  \nb") == ["a", "b"])
        #expect(BooOutputFilter.lines((1...2500).map(String.init).joined(separator: "\n")).first == "501")
    }

    @Test func linksAcceptOnlyKnownShapes() throws {
        func link(_ text: String) -> BooLink? { URL(string: text).flatMap(BooLink.init) }
        #expect(link("boo://tab?dir=/tmp/a%20b") == .tab(directory: "/tmp/a b"))
        #expect(link("boo://config/Dev%20server") == .config(name: "Dev server"))
        #expect(link("boo://group/work") == .group(name: "work"))
        #expect(link("boo://tab?dir=relative") == nil)
        #expect(link("boo://config/") == nil)
        #expect(link("boo://run?cmd=ls") == nil)
        #expect(link("https://config/x") == nil)
    }

    @Test func switcherFindsTheLatestLineOfOutput() {
        #expect(BooSwitcher.lastLine(containing: "error", in: "Error one\r\nok\n  error two  \n") == "error two")
        #expect(BooSwitcher.lastLine(containing: "nope", in: "a\nb") == nil)
    }

    @Test func savedOutputCannotCarryEscapeSequences() {
        #expect(BooPaneSession.clean("a\u{1b}]0;x\u{07}\nb\tc\u{9b}\r\n  \n\n") == "a]0;x\nb\tc")
        #expect(BooPaneSession.clean(String(repeating: "x\n", count: 3000)).split(separator: "\n").count == 2000)
        #expect(BooPaneSession(scrollback: "", resume: nil).replay == "")
        #expect(BooPaneSession(scrollback: "a\nb", resume: nil).replay.contains("a\r\nb\r\n"))
    }

    @Test func agentsAreRecognisedByTheirExecutable() {
        #expect(BooPaneSession.resumeCommand(executable: "/Users/u/.local/share/claude/versions/2.1.0") == "claude --continue")
        #expect(BooPaneSession.resumeCommand(executable: "/opt/homebrew/bin/opencode") == "opencode --continue")
        #expect(BooPaneSession.resumeCommand(executable: "/bin/zsh") == nil)
    }

    @Test func savedSessionsArePrivateAndReadOnce() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let id = UUID()
        let session = BooPaneSession(scrollback: "hi", resume: "claude --continue")
        BooPaneSession.write([id: session], to: directory)
        let path = directory.appendingPathComponent(id.uuidString).path
        #expect(try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int == 0o600)
        #expect(BooPaneSession.take(id, from: directory) == session)
        #expect(BooPaneSession.take(id, from: directory) == nil)
    }

    @Test func activityFollowsAnAgentThroughItsStates() {
        func run(_ events: [BooEvent], watched: Bool = false) -> BooPaneActivity {
            events.reduce(BooPaneActivity()) { $0.applying($1, watched: watched) }
        }
        #expect(run([.working]).state == .working)
        #expect(run([.working, .notified]) == .init(state: .waiting, unread: true))
        #expect(run([.working, .bell]).state == .waiting)
        #expect(run([.working, .progressEnded]) == .init(state: .done, unread: true))
        #expect(run([.working, .progressEnded, .seen]) == .init())
        #expect(run([.working, .seen]).state == .working)
        #expect(run([.working, .progressEnded], watched: true) == .init())
        #expect(run([.progressEnded]) == .init())
        #expect(run([.commandFinished(exit: 0, seconds: 1)]) == .init())
        #expect(run([.commandFinished(exit: 0, seconds: 75)]).state == .done)
        #expect(run([.commandFinished(exit: 2, seconds: 1)]) == .init(state: .failed, unread: true, failure: "exit 2 · 1s"))
        #expect(run([.commandFinished(exit: 2, seconds: 1), .commandFinished(exit: 0, seconds: 1)], watched: true).failure == nil)
        #expect(BooPaneActivity.duration(3725) == "1h 2m")
        #expect([BooState.idle, .waiting, .working, .done].max() == .waiting)
        #expect(BooState.failed > BooState.working)
    }

    @Test func shortstatAndRemoteParsing() {
        let parse = BooRepoStatus.parseShortstat
        #expect(parse(" 3 files changed, 42 insertions(+), 7 deletions(-)\n") == .init(added: 42, removed: 7))
        #expect(parse(" 1 file changed, 1 deletion(-)\n") == .init(added: 0, removed: 1))
        #expect(parse("") == nil)

        let remote = BooRepoStatus.parseRemote
        let azure = BooRepoStatus.Remote.azure(organization: "org", project: "My Project", repository: "repo")
        #expect(remote("git@github.com:o/r.git\n") == .github)
        #expect(remote("https://github.com/o/r") == .github)
        #expect(remote("git@ssh.dev.azure.com:v3/org/My%20Project/repo") == azure)
        #expect(remote("https://org@dev.azure.com/org/My%20Project/_git/repo") == azure)
        #expect(remote("https://org.visualstudio.com/DefaultCollection/My%20Project/_git/repo") == azure)
        #expect(remote("https://gitlab.com/o/r.git") == nil)
        #expect(remote("/local/path") == nil)
    }

    @Test func groupsStayTogetherAndPinnedComeFirst() {
        let a = UUID(), b = UUID()
        #expect(BooStore.blocks([a, nil, b, a], pinned: []) == [[0, 3], [1], [2]])
        #expect(BooStore.blocks([a, nil, b, a], pinned: [b]) == [[2], [0, 3], [1]])
        #expect(BooStore.blocks([], pinned: []) == [])
    }

    @Test func droppedTabsLandBesideTheTarget() {
        let order = ["a", "b", "c", "d"]
        func moved(_ moving: [String], _ target: [String], after: Bool) -> [String]? {
            BooStore.moved(moving, in: order, beside: target, after: after)
        }
        #expect(moved(["a"], ["c"], after: false) == ["b", "a", "c", "d"])
        #expect(moved(["a"], ["c"], after: true) == ["b", "c", "a", "d"])
        #expect(moved(["d"], ["b"], after: false) == ["a", "d", "b", "c"])
        // A whole group goes before or after another whole block.
        #expect(moved(["a", "b"], ["c", "d"], after: true) == ["c", "d", "a", "b"])
        // The first tab of a group dropped above its own group stays put and only leaves it.
        #expect(moved(["a"], ["a", "b"], after: false) == order)
        // Dropped on itself, or dragged in from another window: nothing moves.
        #expect(moved(["a"], ["a"], after: true) == nil)
        #expect(moved(["z"], ["a"], after: true) == nil)
    }

    @Test func gitBranchFromRepoSubfolderWorktreeAndOutside() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        func write(_ text: String, _ path: String) throws {
            let url = root.appendingPathComponent(path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        try write("ref: refs/heads/feature/x\n", "repo/.git/HEAD")
        try write("", "repo/src/a")
        try write("0123456789abcdef\n", "detached/.git/HEAD")
        try write("gitdir: ../repo/.git\n", "tree/.git")
        try write("", "plain/a")

        func branch(_ path: String) -> String? { BooTabs.gitBranch(at: root.appendingPathComponent(path).path) }
        #expect(branch("repo/src") == "feature/x")
        #expect(branch("detached") == "0123456")
        #expect(branch("tree") == "feature/x")
        #expect(branch("plain") == nil)
    }

    @Test func settingAValueKeepsTheRestOfTheFile() {
        let text = "# mine\nfont-size = 12\nfont-size = 13\n\npalette = 0=#000000\npalette = 1=#111111\n"
        #expect(BooConfigFile.setting("font-size", to: "15", in: text)
            == "# mine\nfont-size = 15\n\npalette = 0=#000000\npalette = 1=#111111\n")
        #expect(BooConfigFile.setting("palette", to: "1=#222222", in: text, prefix: "1=")
            == text.replacingOccurrences(of: "1=#111111", with: "1=#222222"))
        #expect(BooConfigFile.setting("theme", to: "Nord", in: text) == text + "theme = Nord\n")
        #expect(BooConfigFile.setting("font-size", to: nil, in: text)
            == "# mine\n\npalette = 0=#000000\npalette = 1=#111111\n")
        #expect(BooConfigFile.setting("title", to: "a\nkeybind = x=quit", in: "") == "title = akeybind = x=quit\n")
    }

    @Test func theMainFontChangesAndFallbacksStay() {
        #expect(BooConfigFile.setting("font-family", to: "C", in: "font-family = A\nfont-family = B\n")
            == "font-family = C\nfont-family = B\n")
    }

    @Test func keybindTriggersMayContainEquals() {
        #expect(BooConfigFile.trigger("super+==increase_font_size:1")?.trigger == "super+=")
        #expect(BooConfigFile.trigger("super+t=new_tab")?.action == "new_tab")
        #expect(BooConfigFile.trigger("nothing") == nil)
    }

    @Test func optionsComeWithTheirHelpAndChoices() {
        let options = BooOption.parse("# The cursor.\n#\n# Valid values are:\n#\n#   * `block`\n#   * `bar`\ncursor-style = block\n\n# Colors.\npalette = 0=#000000\npalette = 1=#111111\n")
        #expect(options.map(\.key) == ["cursor-style", "palette"])
        #expect(options[0].choices == ["block", "bar"])
        #expect(options[0].defaultValue == "block")
        #expect(options[1].choices == [])
    }

    @Test func writingGoesThroughASymlinkAndKeepsPermissions() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let real = folder.appendingPathComponent("real"), link = folder.appendingPathComponent("config")
        try Data("a = 1\n".utf8).write(to: real)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: real.path)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        try BooConfigFile.write("a = 2\n", to: link)
        #expect(try String(contentsOf: real, encoding: .utf8) == "a = 2\n")
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == real.path)
        #expect(try FileManager.default.attributesOfItem(atPath: real.path)[.posixPermissions] as? Int == 0o600)
    }

    @Test func choosingAThemeShelvesColorsAndNoThemeRestoresThem() {
        let text = "background = #050505\npalette = 0=#000000\nfont-size = 13\n"
        let themed = BooConfigFile.theme("Nord", in: text)
        #expect(themed == "#boo-theme# background = #050505\n#boo-theme# palette = 0=#000000\nfont-size = 13\ntheme = Nord\n")
        #expect(BooConfigFile.theme(nil, in: themed) == text)
    }

    /// A row for a name Boo does not have shows nothing, and a menu value it rejects cannot be saved.
    @MainActor @Test func everySettingsRowAndMenuValueIsKnownToBoo() throws {
        func boo(_ arguments: [String]) throws -> (Int32, String) {
            let process = Process(), pipe = Pipe()
            process.executableURL = Bundle.main.executableURL
            process.arguments = arguments
            process.standardOutput = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
        }
        let options = BooOption.parse(try boo(["+show-config", "--default", "--docs"]).1)
        let byKey = Dictionary(uniqueKeysWithValues: options.map { ($0.key, $0) })
        let keys = BooSettingsSection.allCases.flatMap(\.groups).flatMap(\.keys)
        #expect(keys.filter { byKey[$0] == nil } == [])

        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        for key in keys {
            for value in BooSettingRow.menus[key] ?? byKey[key]?.choices ?? [] {
                try Data("\(key) = \(value)\n".utf8).write(to: file)
                let result = try boo(["+validate-config", "--config-file=" + file.path])
                #expect(result.0 == 0, "\(key) = \(value): \(result.1)")
            }
        }
    }
}
