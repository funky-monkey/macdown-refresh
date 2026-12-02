import AppKit
import Foundation

// macdown — open files (or piped Markdown) in MacDown Refresh.

let commandName = "macdown"

func printHelp() {
    print("""
    usage: \(commandName) [file ...]

    Open files in MacDown Refresh. Markdown piped to standard input
    (cat notes.md | \(commandName)) opens as a new document.

    Options:
      -v, --version   Print the version and exit.
      -h, --help      Print this help message and exit.
    """)
}

func fail(_ message: String, code: Int32) -> Never {
    FileHandle.standardError.write(Data("\(commandName): \(message)\n".utf8))
    exit(code)
}

let options = Options(arguments: Array(CommandLine.arguments.dropFirst()))

if let flag = options.unknown.first {
    fail("unknown option \(flag). Try '\(commandName) --help'.", code: EX_USAGE)
}
if options.showHelp {
    printHelp()
    exit(EXIT_SUCCESS)
}
guard let app = AppBundle.locate() else {
    fail("MacDown Refresh was not found. Install it in /Applications.", code: EX_UNAVAILABLE)
}
if options.showVersion {
    print("\(app.name) version \(app.version) (build \(app.build))")
    exit(EXIT_SUCCESS)
}

if let data = PipedInput.read() {
    do {
        Handoff.set(try PipedInput.store(data), forKey: Handoff.pipedContentKey, suite: app.bundleIdentifier)
    } catch {
        fail("could not store piped input: \(error.localizedDescription)", code: EX_CANTCREAT)
    }
}
Handoff.set(Handoff.absolutePaths(options.paths), forKey: Handoff.filesToOpenKey, suite: app.bundleIdentifier)
Handoff.synchronize(suite: app.bundleIdentifier)

let configuration = NSWorkspace.OpenConfiguration()
configuration.activates = true
do {
    _ = try await NSWorkspace.shared.openApplication(at: app.url, configuration: configuration)
} catch {
    fail("could not launch \(app.name): \(error.localizedDescription)", code: EX_UNAVAILABLE)
}
Handoff.notify(bundleIdentifier: app.bundleIdentifier)
