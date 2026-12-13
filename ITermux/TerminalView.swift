import SwiftUI
import ITermuxCore

private enum TerminalWorkspaceTab: String, CaseIterable, Identifiable {
    case console = "Console"
    case session = "Session"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .console: return "terminal"
        case .session: return "info.circle"
        }
    }
}

struct TerminalView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @FocusState private var inputFocused: Bool
    @State private var selectedTab: TerminalWorkspaceTab = .console

    private let accent = Color(red: 0.36, green: 0.92, blue: 0.56)
    private let terminalBackground = Color(red: 0.035, green: 0.047, blue: 0.055)
    private let panelBackground = Color(red: 0.075, green: 0.09, blue: 0.10)

    var body: some View {
        VStack(spacing: 0) {
            header

            workspaceTabs
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 10)
                .background(panelBackground)

            Group {
                switch selectedTab {
                case .console:
                    consoleOutput
                case .session:
                    sessionOverview
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(terminalBackground)

            commandBar
            shortcutBar
        }
        .background(terminalBackground)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 38, height: 38)
                Image(systemName: "terminal.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("ITermux")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("LOCAL DEVELOPMENT")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
                Text("Offline")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(accent)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(accent.opacity(0.10), in: Capsule())
            .accessibilityLabel("Local runtime offline mode")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(panelBackground)
    }

    private var workspaceTabs: some View {
        HStack(spacing: 4) {
            ForEach(TerminalWorkspaceTab.allCases) { tab in
                Button {
                    selectedTab = tab
                    if tab == .console {
                        inputFocused = false
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 12, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(selectedTab == tab ? .white : .secondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background {
                        if selectedTab == tab {
                            Capsule().fill(Color.white.opacity(0.10))
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if selectedTab == tab {
                            Capsule()
                                .fill(accent)
                                .frame(height: 2)
                                .padding(.horizontal, 10)
                                .offset(y: 7)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
            }
            Spacer()
            Text("v0.1")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
    }

    private var consoleOutput: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(engine.lines) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            if line.kind == .command {
                                Text("›")
                                    .foregroundStyle(accent)
                                    .fontWeight(.bold)
                            } else {
                                Text(" ")
                            }

                            Text(line.text.isEmpty ? " " : line.text)
                                .font(.system(size: 13, weight: .regular, design: .monospaced))
                                .foregroundStyle(color(for: line.kind))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .id(line.id)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: engine.lines.count) { _, _ in
                if let last = engine.lines.last {
                    withAnimation(.easeOut(duration: 0.18)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var sessionOverview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("WORKSPACE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(accent)
                    Text("Local session")
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("A sandboxed command environment on this device.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    metricCard(
                        title: "Output lines",
                        value: String(engine.lines.count),
                        symbol: "text.alignleft"
                    )
                    metricCard(
                        title: "Runtime",
                        value: "Local",
                        symbol: "iphone"
                    )
                }

                VStack(alignment: .leading, spacing: 9) {
                    Label("Working directory", systemImage: "folder")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text(engine.runtime.promptPath)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(panelBackground, in: RoundedRectangle(cornerRadius: 12))
                }

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.shield")
                        .foregroundStyle(accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sandbox protection")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("Local file operations stay inside the ITermux documents directory. This milestone does not provide a Linux kernel, root access, or arbitrary executable launching.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(13)
                .background(panelBackground, in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(16)
        }
    }

    private var commandBar: some View {
        HStack(spacing: 10) {
            Text("›")
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(accent)

            TextField("Enter command…", text: $engine.input)
                .font(.system(size: 14, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .focused($inputFocused)
                .onSubmit { engine.submit() }
                .accessibilityLabel("Terminal command")

            Button(action: engine.submit) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 27))
                    .foregroundStyle(accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Run command")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(panelBackground)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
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
        .padding(.horizontal, 9)
        .padding(.vertical, 9)
        .background(panelBackground)
    }

    private func metricCard(title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(accent)
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(panelBackground, in: RoundedRectangle(cornerRadius: 13))
    }

    private func color(for kind: TerminalLine.Kind) -> Color {
        switch kind {
        case .normal: return Color(white: 0.86)
        case .command: return accent
        case .error: return .red
        case .success: return Color(red: 0.45, green: 0.9, blue: 0.55)
        }
    }

    private func keyButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(title == "CANCEL" ? Color.orange : Color.white.opacity(0.82))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }
}
