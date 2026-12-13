import SwiftUI
import ITermuxCore

struct ConnectionsView: View {
    @State private var displayName = "My server"
    @State private var hostname = ""
    @State private var port = "22"
    @State private var username = ""
    @State private var password = ""
    @State private var status = "Not connected"
    @State private var isWorking = false
    @State private var showingTrustPrompt = false
    @State private var challengeTitle = "Verify server identity"
    @State private var challengeMessage = ""
    @State private var pendingHost: SSHHost?
    @State private var sftpClient: CitadelSFTPClient?
    @State private var transport = CitadelSSHTransport()

    private var host: SSHHost {
        SSHHost(
            name: displayName,
            hostname: hostname.trimmingCharacters(in: .whitespacesAndNewlines),
            port: Int(port) ?? 22,
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            credentialIdentifier: credentialIdentifier
        )
    }

    private var credentialIdentifier: String {
        "\(username.trimmingCharacters(in: .whitespacesAndNewlines))@\(hostname.trimmingCharacters(in: .whitespacesAndNewlines)):\(port)"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("SSH host") {
                    TextField("Connection name", text: $displayName)
                        .textInputAutocapitalization(.words)
                    TextField("Hostname or IP", text: $hostname)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("Port", text: $port)
                        .keyboardType(.numberPad)
                    TextField("Username", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $password)
                }

                Section {
                    Button {
                        Task { await connect() }
                    } label: {
                        HStack {
                            if isWorking { ProgressView() }
                            Text(isWorking ? "Connecting…" : "Connect securely")
                        }
                    }
                    .disabled(isWorking || hostname.isEmpty || username.isEmpty || password.isEmpty)
                    Button("Disconnect", role: .destructive) {
                        Task {
                            await transport.disconnect()
                            sftpClient = nil
                            status = "Disconnected"
                        }
                    }
                    .disabled(isWorking)
                }

                Section("Connection status") {
                    Text(status)
                        .font(.footnote)
                        .textSelection(.enabled)
                }

                Section("Security") {
                    Label("Passwords stored in device-only Keychain", systemImage: "key.fill")
                    Label("Unknown and changed host keys are blocked", systemImage: "lock.shield")
                    Text("On first connection, compare the SHA-256 fingerprint with the server administrator before trusting it. A changed fingerprint must be investigated before replacement.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("PTY and SFTP") {
                    if let sftpClient {
                        NavigationLink {
                            SFTPBrowserView(client: sftpClient)
                        } label: {
                            Label("Browse remote files (SFTP)", systemImage: "folder")
                        }
                    } else {
                        Label("Connect to enable remote SFTP browsing", systemImage: "folder")
                    }
                    Label("Interactive iOS PTY is still under implementation", systemImage: "terminal")
                }
            }
            .navigationTitle("Connections")
            .alert(challengeTitle, isPresented: $showingTrustPrompt) {
                Button("Trust fingerprint", role: .destructive) {
                    Task { await confirmHostKey() }
                }
                Button("Cancel", role: .cancel) {
                    pendingHost = nil
                    status = "Connection blocked: host key not trusted"
                }
            } message: {
                Text(challengeMessage)
            }
        }
    }

    @MainActor
    private func connect() async {
        guard let numericPort = Int(port), (1...65_535).contains(numericPort) else {
            status = "Invalid port. Use 1–65535."
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            let selectedHost = host
            try selectedHost.validate()
            try SSHKeychainStore().save(secret: Data(password.utf8), for: selectedHost.credentialIdentifier)
            try await transport.connect(to: selectedHost, privateKey: nil)
            sftpClient = try await transport.openSFTPClient()
            status = "SSH authenticated. SFTP is ready."
        } catch {
            if let challenge = await transport.pendingHostKeyChallenge() {
                pendingHost = host
                switch challenge.decision {
                case .unknown(let fingerprint):
                    challengeTitle = "Trust this SSH server?"
                    challengeMessage = "First connection to \(hostname):\(port).\n\nSHA-256 fingerprint:\n\(fingerprint)\n\nOnly continue if this exactly matches a fingerprint obtained from a trusted server administrator."
                case .changed(let previous, let presented):
                    challengeTitle = "Server identity changed"
                    challengeMessage = "Previously trusted:\n\(previous)\n\nPresented now:\n\(presented)\n\nThis may indicate server reinstallation or a man-in-the-middle attack. Verify out-of-band before replacing the stored fingerprint."
                case .trusted:
                    challengeTitle = "Verify server identity"
                    challengeMessage = "The stored server identity could not be verified."
                }
                showingTrustPrompt = true
                status = "Connection blocked pending fingerprint confirmation"
            } else {
                status = "Connection failed: \(error.localizedDescription)"
            }
        }
    }

    @MainActor
    private func confirmHostKey() async {
        guard let selectedHost = pendingHost else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await transport.trustPendingHostKey(for: selectedHost)
            try await transport.connect(to: selectedHost, privateKey: nil)
            sftpClient = try await transport.openSFTPClient()
            status = "SSH authenticated. Host fingerprint pinned; SFTP is ready."
            pendingHost = nil
        } catch {
            status = "Reconnect failed: \(error.localizedDescription)"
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
