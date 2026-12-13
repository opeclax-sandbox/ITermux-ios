import SwiftUI

struct ConnectionsView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "SSH is coming next",
                systemImage: "network",
                description: Text("The v0.1 milestone focuses on the offline Local Runtime. SSH transport and host profiles will be added in a later release.")
            )
            .navigationTitle("Connections")
        }
    }
}

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Terminal") {
                    LabeledContent("Mode", value: "Local Runtime")
                    LabeledContent("Scrollback", value: "600 lines")
                    LabeledContent("Theme", value: "Dark")
                }
                Section("About") {
                    LabeledContent("Version", value: "0.1.0")
                    LabeledContent("Platform", value: "iOS 17+")
                }
            }
            .navigationTitle("Settings")
        }
    }
}
