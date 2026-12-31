import Foundation
import Testing
@testable import Boo

struct BooTabsTests {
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
}
