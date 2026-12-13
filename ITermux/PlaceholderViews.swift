import SwiftUI

struct ConnectionsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("SSH Runtime") {
                    Label("SSH host profiles", systemImage: "server.rack")
                    Label("PTY terminal sessions", systemImage: "terminal")
                    Label("Private keys in iOS Keychain", systemImage: "key.horizontal")
                }
                Section {
                    Text("The SSH transport adapter is not connected yet. Host-key verification, authentication and PTY lifecycle must be implemented before remote connections can be enabled.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("SFTP") {
                    Label("Browse remote directories", systemImage: "folder")
                    Label("Upload and download", systemImage: "arrow.up.arrow.down")
                    Label("Rename and delete", systemImage: "pencil.and.trash")
                    Text("SFTP operation contracts are defined; a concrete SSH/SFTP backend and end-to-end tests remain.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Connections")
        }
    }
}

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Terminal") {
                    LabeledContent("Renderer", value: "SwiftTerm")
                    LabeledContent("Local execution", value: "Sandboxed LocalRuntime")
                    LabeledContent("Scrollback", value: "600 lines")
                    LabeledContent("Theme", value: "Dark")
                }
                Section("Security") {
                    LabeledContent("Credential storage", value: "iOS Keychain")
                    LabeledContent("Accessibility", value: "When unlocked · this device only")
                }
                Section("About") {
                    LabeledContent("Version", value: "0.2.0-dev")
                    LabeledContent("Platform", value: "iOS 17+")
                }
            }
            .navigationTitle("Settings")
        }
    }
}
