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
    @State private var command = ""
    @FocusState private var commandFocused: Bool
    private let accent = Color.green

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Terminal").font(.title2.weight(.semibold))
                    Text("Native macOS PTY · /bin/\(session.shellName)")
                        .font(.caption).foregroundStyle(.secondary)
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
            ScrollViewReader { proxy in
                ScrollView {
                    Text(session.output.isEmpty ? "Starting native shell…" : session.output)
                        .font(.system(size: 13, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .id("terminal-output")
                }
                .onChange(of: session.output) { _, _ in
                    proxy.scrollTo("terminal-output", anchor: .bottom)
                }
            }
            Divider()
            HStack(spacing: 10) {
                Text("›").font(.system(size: 20, weight: .bold, design: .monospaced)).foregroundStyle(accent)
                TextField("Run shell command…", text: $command)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .focused($commandFocused)
                    .onSubmit {
                        session.sendLine(command)
                        command = ""
                    }
                Button("Send") {
                    session.sendLine(command)
                    command = ""
                }
                .keyboardShortcut(.return, modifiers: [.command])
                .buttonStyle(.borderedProminent)
                .disabled(!session.isRunning || command.isEmpty)
            }
            .padding(14)
        }
        .background(.background)
        .onAppear { session.start() }
        .onDisappear { session.stop() }
        .toolbar {
            ToolbarItemGroup {
                Button("pwd") { session.sendLine("pwd") }
                Button("ls") { session.sendLine("ls -la") }
                Button("Clear") { session.send("clear\n") }
            }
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
