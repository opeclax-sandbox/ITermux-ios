import SwiftUI
import ITermuxCore

struct TerminalView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ITermux").font(.headline.monospaced())
                    Text("LOCAL · OFFLINE").font(.caption2.monospaced()).foregroundStyle(.green)
                }
                Spacer()
                Circle().fill(.green).frame(width: 8, height: 8)
                Text("Ready").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(Color(uiColor: .secondarySystemBackground))

            SwiftTermSurface(lines: engine.lines)
                .background(Color.black)
                .accessibilityLabel("Terminal emulator output")

            HStack(spacing: 8) {
                Text("›").font(.system(.title2, design: .monospaced, weight: .bold)).foregroundStyle(.green)
                TextField("Enter command…", text: $engine.input)
                    .font(.system(size: 14, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($inputFocused)
                    .onSubmit { engine.submit() }
                    .accessibilityLabel("Terminal command")
                Button(action: engine.submit) {
                    Image(systemName: "arrow.up.circle.fill").font(.title2).foregroundStyle(.green)
                }
                .accessibilityLabel("Run command")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(uiColor: .secondarySystemBackground))

            HStack(spacing: 0) {
                keyButton("TAB") { engine.insert("    ") }
                keyButton("CANCEL") { engine.cancelInput() }
                keyButton("↑") { engine.historyPrevious() }
                keyButton("↓") { engine.historyNext() }
                keyButton("help") { engine.insert("help") }
                keyButton("ls") { engine.insert("ls ") }
                keyButton("pwd") { engine.insert("pwd") }
            }
            .padding(.vertical, 7)
            .background(Color(uiColor: .systemBackground))
        }
        .background(.black)
    }

    private func color(for kind: TerminalLine.Kind) -> Color {
        switch kind {
        case .normal: return Color(white: 0.86)
        case .command: return .green
        case .error: return .red
        case .success: return Color(red: 0.45, green: 0.9, blue: 0.55)
        }
    }

    private func keyButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Color(uiColor: .tertiarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 3)
    }
}
