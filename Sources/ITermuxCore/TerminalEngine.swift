import Combine
import Foundation

public struct TerminalLine: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable { case normal, command, error, success }
    public let id: UUID
    public let text: String
    public let kind: Kind

    public init(text: String, kind: Kind = .normal) {
        self.id = UUID()
        self.text = text
        self.kind = kind
    }
}

@MainActor
public final class TerminalEngine: ObservableObject {
    @Published public private(set) var lines: [TerminalLine] = []
    @Published public var input: String = ""

    public let runtime: LocalRuntime
    private var history: [String] = []
    private var historyIndex: Int?

    public init(runtime: LocalRuntime) {
        self.runtime = runtime
        lines = [
            TerminalLine(text: "ITermux Local Runtime v0.1", kind: .success),
            TerminalLine(text: "Offline built-ins · sandboxed filesystem"),
            TerminalLine(text: "Type 'help' to see available commands."),
            TerminalLine(text: "")
        ]
    }

    public func submit() {
        let command = input.trimmingCharacters(in: .whitespacesAndNewlines)
        input = ""
        guard !command.isEmpty else { return }

        history.append(command)
        historyIndex = nil
        append(TerminalLine(text: "itermux:\(runtime.promptPath)$ \(command)", kind: .command))

        let result = runtime.execute(command)
        if result.shouldClear {
            lines.removeAll()
            return
        }
        result.output.forEach { append(TerminalLine(text: $0)) }
        if let error = result.error {
            append(TerminalLine(text: error, kind: .error))
        }
    }

    public func cancelInput() {
        input = ""
    }

    public func insert(_ value: String) {
        input.append(value)
    }

    public func historyPrevious() {
        guard !history.isEmpty else { return }
        let next = historyIndex.map { max(0, $0 - 1) } ?? (history.count - 1)
        historyIndex = next
        input = history[next]
    }

    public func historyNext() {
        guard let index = historyIndex else { return }
        if index + 1 < history.count {
            historyIndex = index + 1
            input = history[index + 1]
        } else {
            historyIndex = nil
            input = ""
        }
    }

    private func append(_ line: TerminalLine) {
        lines.append(line)
        if lines.count > 600 {
            lines.removeFirst(lines.count - 600)
        }
    }
}
