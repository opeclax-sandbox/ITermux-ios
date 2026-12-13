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
                Label(section.rawValue, systemImage: section.symbol).tag(section)
            }
            .listStyle(.sidebar)
            .navigationTitle("ITermux")
            .navigationSplitViewColumnWidth(min: 180, ideal: 210)
        } detail: {
            Group {
                switch selection ?? .terminal {
                case .terminal: TerminalWorkspaceView()
                case .files: FilesWorkspaceView()
                case .connections: ConnectionsWorkspaceView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
    }
}

private struct TerminalWorkspaceView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @StateObject private var session = PTYSession()
    private let accent = Color.green

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Terminal").font(.title2.weight(.semibold))
                    Text("Native PTY · \(session.shellName) · \(session.workingDirectory)")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Circle().fill(session.isRunning ? Color.green : Color.gray).frame(width: 8, height: 8)
                Text(session.isRunning ? "RUNNING" : "STOPPED")
                    .font(.caption.weight(.semibold)).foregroundStyle(session.isRunning ? .green : .secondary)
                Button("Restart") { session.stop(); session.start() }
                    .disabled(session.isRunning)
                Button("Ctrl+C") { session.interrupt() }
                    .keyboardShortcut(".", modifiers: [.control])
                    .disabled(!session.isRunning)
            }
            .padding(16)
            Divider()
            GeometryReader { geometry in
                PTYTerminalView(output: session.output) { input in
                    session.send(input)
                }
                .onAppear { updateTerminalSize(geometry.size) }
                .onChange(of: geometry.size) { _, size in updateTerminalSize(size) }
            }
            .background(Color(nsColor: .textBackgroundColor))
        }
        .background(.background)
        .onAppear { session.start() }
        .onDisappear { session.stop() }
        .onReceive(NotificationCenter.default.publisher(for: .itermuxInterruptShell)) { _ in
            session.interrupt()
        }
        .onReceive(NotificationCenter.default.publisher(for: .itermuxShowShellHelp)) { _ in
            session.sendLine("help")
        }
        .toolbar {
            ToolbarItemGroup {
                Button("pwd") { session.sendLine("pwd") }
                Button("ls") { session.sendLine("ls -la") }
                Button("Clear") { session.send("clear\r") }
            }
        }
    }

    private func updateTerminalSize(_ size: CGSize) {
        let columns = max(20, Int(size.width / 8.0))
        let rows = max(5, Int(size.height / 17.0))
        session.resize(columns: columns, rows: rows)
    }
}

private struct FilesWorkspaceView: View {
    @EnvironmentObject private var engine: TerminalEngine
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Files").font(.title2.weight(.semibold))
            Text(engine.runtime.currentDirectory.path)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary).textSelection(.enabled)
            ContentUnavailableView(
                "Native file browser foundation",
                systemImage: "folder",
                description: Text("The native shell now runs with the macOS user's permissions. A scoped file browser and permission prompts are the next slice.")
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
            description: Text("Local zsh/bash now runs through a PTY. SSH transport, host-key verification and SFTP remain separate follow-up work.")
        )
    }
}

struct SettingsView: View {
    var body: some View {
        Form {
            Section("Runtime") {
                LabeledContent("Engine", value: "ITermuxCore (shared)")
                LabeledContent("macOS shell", value: "/bin/zsh or /bin/bash")
                LabeledContent("Terminal transport", value: "forkpty / PTY")
                LabeledContent("iOS runtime", value: "Existing sandbox")
            }
            Section("Platform") {
                LabeledContent("App", value: "ITermux for macOS")
                LabeledContent("Minimum OS", value: "macOS 14")
                LabeledContent("Architecture", value: "Hybrid SwiftUI")
            }
        }
        .formStyle(.grouped).padding(20).frame(maxWidth: 620, alignment: .topLeading)
    }
}
