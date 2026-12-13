#if canImport(UIKit) && canImport(SwiftTerm)
import SwiftUI
import UIKit
import SwiftTerm

/// SwiftTerm renderer for LocalRuntime output. Command editing remains in SwiftUI,
/// so the existing sandboxed command engine is unchanged.
@MainActor
public struct SwiftTermSurface: UIViewRepresentable {
    public let lines: [TerminalLine]

    public init(lines: [TerminalLine]) {
        self.lines = lines
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeUIView(context: Context) -> SwiftTerm.TerminalView {
        let view = SwiftTerm.TerminalView(frame: .zero)
        view.backgroundColor = .black
        // SwiftTerm's UIKit TerminalView supplies native long-press selection,
        // Select All, Copy and Paste actions backed by UIPasteboard.
        context.coordinator.render(lines, into: view)
        return view
    }

    public func updateUIView(_ view: SwiftTerm.TerminalView, context: Context) {
        context.coordinator.render(lines, into: view)
    }

    @MainActor
    public final class Coordinator {
        private var renderedCount = 0

        func render(_ lines: [TerminalLine], into view: SwiftTerm.TerminalView) {
            if lines.count < renderedCount {
                let reset = Array("\u{001B}c".utf8)
                view.feed(byteArray: reset[...])
                renderedCount = 0
            }
            guard renderedCount < lines.count else { return }
            let delta = lines[renderedCount...].map { $0.text }.joined(separator: "\r\n") + "\r\n"
            let bytes = Array(delta.utf8)
            view.feed(byteArray: bytes[...])
            renderedCount = lines.count
        }
    }
}
#endif
