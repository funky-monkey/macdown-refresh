import Foundation

/// Markdown piped to the tool, e.g. `cat notes.md | macdown`.
enum PipedInput {
    /// Returns piped data, or nil when stdin is a terminal or carries nothing.
    /// Waits briefly for a slow writer, but never blocks on an idle inherited pipe.
    static func read(waitMilliseconds: Int32 = 200) -> Data? {
        guard isatty(STDIN_FILENO) == 0 else { return nil }
        var descriptor = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
        guard poll(&descriptor, 1, waitMilliseconds) > 0,
              descriptor.revents & Int16(POLLIN | POLLHUP) != 0 else { return nil }
        let data = FileHandle.standardInput.readDataToEndOfFile()
        return data.isEmpty ? nil : data
    }

    /// Stores the data in a temporary file the app opens on launch; returns its path.
    static func store(_ data: Data) throws -> String {
        let name = "\(ProcessInfo.processInfo.globallyUniqueString)_pipedText.txt"
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(name)
        try data.write(to: url)
        return url.path
    }
}
