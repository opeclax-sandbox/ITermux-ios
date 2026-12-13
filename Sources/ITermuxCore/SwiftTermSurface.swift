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
        // Native iOS long-press/drag selection, Copy/Select All context menu,
        // and the system pasteboard are provided by SwiftTerm's UIKit view.
        view.copyOnSelect = .clipboard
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
                view.feed(byteArray: Array("\u{001B}c".utf8))
                renderedCount = 0
            }
            guard renderedCount < lines.count else { return }
            let delta = lines[renderedCount...].map { $0.text }.joined(separator: "\r\n") + "\r\n"
            view.feed(byteArray: Array(delta.utf8))
            renderedCount = lines.count
        }
    }
}
#endif
