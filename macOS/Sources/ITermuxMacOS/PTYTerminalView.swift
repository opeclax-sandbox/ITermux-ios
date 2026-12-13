import AppKit
import SwiftUI

private final class TerminalTextView: NSTextView {
    var onInput: ((String) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        let control = event.modifierFlags.contains(.control)
        if control, let key = event.charactersIgnoringModifiers?.lowercased() {
            let controlKeys: [String: String] = ["c": "\u{03}", "d": "\u{04}", "z": "\u{1a}", "l": "\u{0c}"]
            if let value = controlKeys[key] { onInput?(value); return }
        }

        let sequences: [UInt16: String] = [
            36: "\r", 48: "\t", 51: "\u{7f}", 53: "\u{1b}",
            123: "\u{1b}[D", 124: "\u{1b}[C", 125: "\u{1b}[B",
            126: "\u{1b}[A", 115: "\u{1b}[H", 119: "\u{1b}[F",
            117: "\u{1b}[3~"
        ]
        if let sequence = sequences[event.keyCode] {
            onInput?(sequence)
        } else if let characters = event.characters, !characters.isEmpty {
            onInput?(characters)
        }
    }
}

struct PTYTerminalView: NSViewRepresentable {
    let output: String
    let onInput: (String) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false

        let textView = TerminalTextView(frame: scrollView.contentView.bounds)
        textView.minSize = NSSize(width: 0, height: scrollView.contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.textColor = .labelColor
        textView.textContainerInset = NSSize(width: 14, height: 14)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.onInput = onInput
        scrollView.documentView = textView
        DispatchQueue.main.async { [weak scrollView, weak textView] in
            guard let scrollView, let textView, let window = scrollView.window else { return }
            window.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? TerminalTextView else { return }
        textView.onInput = onInput
        if textView.string != output {
            textView.string = output
            textView.scrollToEndOfDocument(nil)
        }
    }
}
