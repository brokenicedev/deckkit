import Foundation

/// Turns arbitrary output chunks into complete lines. Handles lines and UTF-8 sequences split
/// across chunks, and `\r\n`. Used by parsers that read output in real time (e.g. TeamCity).
public struct LineSplitter: Sendable {
    private var pending = Data()

    public init() {}

    /// Appends a chunk and returns the lines it completed (without terminators).
    public mutating func append(_ chunk: Data) -> [String] {
        pending.append(chunk)
        var lines: [String] = []
        while let newline = pending.firstIndex(of: 0x0A) {
            var line = pending[pending.startIndex..<newline]
            if line.last == 0x0D { line = line.dropLast() }
            lines.append(String(decoding: line, as: UTF8.self))
            pending.removeSubrange(pending.startIndex...newline)
        }
        return lines
    }

    /// Returns the trailing partial line, if any, at end of stream.
    public mutating func flush() -> String? {
        defer { pending.removeAll() }
        guard !pending.isEmpty else { return nil }
        var line = pending[...]
        if line.last == 0x0D { line = line.dropLast() }
        return String(decoding: line, as: UTF8.self)
    }
}
