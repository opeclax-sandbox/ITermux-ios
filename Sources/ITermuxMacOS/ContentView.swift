import SwiftUI
import ITermuxCore

private enum WorkspaceSection: String, CaseIterable, Identifiable {
    case terminal = "Terminal"
    case files = "Files"
    case connections = "Connections"
    case settings = "Settings"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .terminal: "terminal"
        case .files: "folder"
        case .connections: "network"
        case .settings: "gearshape"
        }
    }
}

struct ContentView: View {
    @State private var selection: WorkspaceSection? = .terminal

    var body: some View {
        NavigationSplitView {
            List(WorkspaceSection.allCases, selection: $selection) { section in
                Label(section.rawValue, systemImage: section.symbol)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .navigationTitle("ITermux")
            .navigationSplitViewColumnWidth(min: 180, ideal: 210)
        } detail: {
            Group {
                switch selection ?? .terminal {
                case .terminal:
                    TerminalWorkspaceView()
                case .files:
                    FilesWorkspaceView()
                case .connections:
                    ConnectionsWorkspaceView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
    }
}

private struct TerminalWorkspaceView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @FocusState private var commandFocused: Bool

    private let accent = Color.green

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Terminal")
                        .font(.title2.weight(.semibold))
                    Text("Shared ITermuxCore · Local sandbox")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Label("LOCAL", systemImage: "lock.shield")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(accent.opacity(0.12), in: Capsule())
            }
            .padding(16)

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 7) {
                        ForEach(engine.lines) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 9) {
                                if line.kind == .command {
                                    Text("›").foregroundStyle(accent).fontWeight(.bold)
                                } else {
                                    Text(" ").foregroundStyle(.secondary)
                                }
                                Text(line.text.isEmpty ? " " : line.text)
                                    .font(.system(size: 13, design: .monospaced))
                                    .foregroundStyle(color(for: line.kind))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .id(line.id)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: engine.lines.count) { _, _ in
                    if let last = engine.lines.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            Divider()

            HStack(spacing: 10) {
                Text("›")
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                TextField("Enter command…", text: $engine.input)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .focused($commandFocused)
                    .onSubmit { engine.submit() }
                    .onReceive(NotificationCenter.default.publisher(for: .itermuxFocusCommandInput)) { _ in
                        commandFocused = true
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .itermuxInsertHelp)) { _ in
                        engine.insert("help")
                        commandFocused = true
                    }
                Button("Run") { engine.submit() }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .buttonStyle(.borderedProminent)
            }
            .padding(14)
        }
        .background(.background)
        .toolbar {
            ToolbarItemGroup {
                Button("help") { engine.insert("help"); commandFocused = true }
                Button("pwd") { engine.insert("pwd"); commandFocused = true }
                Button("ls") { engine.insert("ls "); commandFocused = true }
            }
        }
    }

    private func color(for kind: TerminalLine.Kind) -> Color {
        switch kind {
        case .normal: .primary
        case .command: accent
        case .error: .red
        case .success: .green
        }
    }
}

private struct FilesWorkspaceView: View {
    @EnvironmentObject private var engine: TerminalEngine

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Files").font(.title2.weight(.semibold))
            Text(engine.runtime.currentDirectory.path)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            ContentUnavailableView(
                "File browser foundation",
                systemImage: "folder",
                description: Text("The shared local runtime already confines file operations to the ITermux workspace. A native file browser is planned for the next MVP slice.")
            )
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct ConnectionsWorkspaceView: View {
    var body: some View {
        ContentUnavailableView(
            "SSH connections are next",
            systemImage: "network",
            description: Text("This macOS milestone reuses the local engine first. SSH transport, host-key verification and SFTP will be integrated in a later slice.")
        )
    }
}

struct SettingsView: View {
    var body: some View {
        Form {
            Section("Runtime") {
                LabeledContent("Engine", value: "ITermuxCore (shared)")
                LabeledContent("Mode", value: "Local sandbox")
                LabeledContent("Scrollback", value: "600 lines")
            }
            Section("Platform") {
                LabeledContent("App", value: "ITermux for macOS")
                LabeledContent("Minimum OS", value: "macOS 14")
                LabeledContent("Architecture", value: "Hybrid SwiftUI")
            }
        }
        .formStyle(.grouped)
        .padding(20)
        .frame(maxWidth: 620, alignment: .topLeading)
    }
}
