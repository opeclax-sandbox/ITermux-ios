import SwiftUI
import ITermuxCore

struct FilesView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @State private var entries: [URL] = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Sandbox", value: "ITermux/Documents")
                    LabeledContent("Location", value: engine.runtime.promptPath)
                }
                Section("Files") {
                    if entries.isEmpty {
                        ContentUnavailableView("No files yet", systemImage: "folder", description: Text("Create files from the Local Terminal using touch or mkdir."))
                    }
                    ForEach(entries, id: \.path) { url in
                        Label(url.lastPathComponent, systemImage: isDirectory(url) ? "folder" : "doc.text")
                    }
                }
            }
            .navigationTitle("Files")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Refresh", systemImage: "arrow.clockwise", action: reload)
                }
            }
            .onAppear(perform: reload)
            .alert("Unable to read files", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func reload() {
        do {
            entries = try FileManager.default.contentsOfDirectory(
                at: engine.runtime.currentDirectory,
                includingPropertiesForKeys: [.isDirectoryKey]
            ).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }
}
