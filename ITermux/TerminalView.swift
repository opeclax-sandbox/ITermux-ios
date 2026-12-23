import SwiftUI
import ITermuxCore

private enum TerminalWorkspaceTab: String, CaseIterable, Identifiable {
    case console = "Console"
    case session = "Session"
    var id: String { rawValue }
    var symbol: String { self == .console ? "terminal" : "info.circle" }
}

struct TerminalView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @FocusState private var inputFocused: Bool
    @State private var selectedTab: TerminalWorkspaceTab = .console

    private let accent = Color(red: 0.36, green: 0.92, blue: 0.56)
    private let background = Color(red: 0.035, green: 0.047, blue: 0.055)
    private let panel = Color(red: 0.075, green: 0.09, blue: 0.10)

    var body: some View {
        VStack(spacing: 0) {
            header
            workspaceTabs
            Group {
                switch selectedTab {
                case .console: consoleOutput
                case .session: sessionOverview
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background)
            commandBar
            shortcutBar
        }
        .background(background)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "terminal.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 3) {
                Text("ITermux").font(.system(size: 17, weight: .bold))
                Text("LOCAL DEVELOPMENT")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .tracking(1.1).foregroundStyle(.secondary)
            }
            Spacer()
            Label("Offline", systemImage: "circle.fill")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(accent)
        }
        .padding(16)
        .background(panel)
    }

    private var workspaceTabs: some View {
        HStack(spacing: 8) {
            ForEach(TerminalWorkspaceTab.allCases) { tab in
                Button {
                    selectedTab = tab
                    inputFocused = false
                } label: {
                    Label(tab.rawValue, systemImage: tab.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(selectedTab == tab ? .white : .secondary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .background(selectedTab == tab ? Color.white.opacity(0.12) : .clear)
                        .overlay(Rectangle().stroke(Color.white.opacity(0.18), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(panel)
    }

    private var consoleOutput: some View {
        SwiftTermSurface(lines: engine.lines)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.black)
            .accessibilityLabel("Terminal emulator output")
    }

    private var sessionOverview: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("SESSION STATUS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.2).foregroundStyle(.secondary)
            statusRow("Runtime", value: "Local sandbox")
            statusRow("Connection", value: "Offline")
            statusRow("Working directory", value: engine.runtime.currentDirectory.path)
            statusRow("SSH", value: "Not connected")
            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background)
    }

    private func statusRow(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.white)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .overlay(Rectangle().stroke(Color.white.opacity(0.16), lineWidth: 1))
    }

    private var commandBar: some View {
        HStack(spacing: 10) {
            Text("›").font(.system(size: 22, weight: .bold, design: .monospaced)).foregroundStyle(accent)
            TextField("Enter command…", text: $engine.input)
                .font(.system(size: 14, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .focused($inputFocused)
                .onSubmit { engine.submit() }
                .accessibilityLabel("Terminal command")
            Button(action: engine.submit) {
                Image(systemName: "arrow.up.square")
                    .font(.system(size: 24)).foregroundStyle(accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Run command")
        }
        .padding(14)
        .background(panel)
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1) }
    }

    private var shortcutBar: some View {
        HStack(spacing: 7) {
            keyButton("TAB") { engine.insert("    ") }
            keyButton("CANCEL") { engine.cancelInput() }
            keyButton("↑") { engine.historyPrevious() }
            keyButton("↓") { engine.historyNext() }
            keyButton("help") { engine.insert("help") }
            keyButton("ls") { engine.insert("ls ") }
            keyButton("pwd") { engine.insert("pwd") }
        }
        .padding(9)
        .background(panel)
    }

    private func keyButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(title == "CANCEL" ? .orange : .white.opacity(0.85))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Color.white.opacity(0.07))
                .overlay(Rectangle().stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
