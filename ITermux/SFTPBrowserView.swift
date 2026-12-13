import SwiftUI
import UniformTypeIdentifiers
import ITermuxCore

/// Lightweight remote file browser. All transfer work is delegated to the
/// bounded-chunk SFTP adapter; local destinations stay inside app Documents.
struct SFTPBrowserView: View {
    let client: CitadelSFTPClient

    @State private var currentPath = "/"
    @State private var entries: [SFTPEntry] = []
    @State private var isLoading = false
    @State private var showingImporter = false
    @State private var status = "Choose a directory to browse."
    @State private var errorMessage: String?
    @State private var showingError = false

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "folder")
                    Text(currentPath)
                        .font(.system(.subheadline, design: .monospaced))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        Task { await loadDirectory() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                }
            }

            Section("Remote files") {
                if isLoading {
                    HStack { Spacer(); ProgressView("Loading…"); Spacer() }
                } else if entries.isEmpty {
                    ContentUnavailableView("Empty directory", systemImage: "folder")
                } else {
                    ForEach(entries) { entry in
                        HStack {
                            Image(systemName: entry.isDirectory ? "folder.fill" : "doc")
                                .foregroundStyle(entry.isDirectory ? .yellow : .secondary)
                            VStack(alignment: .leading) {
                                Text(entry.name).lineLimit(1)
                                if !entry.isDirectory {
                                    Text(ByteCountFormatter.string(fromByteCount: entry.size, countStyle: .file))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if entry.isDirectory {
                                Button {
                                    currentPath = entry.path
                                    Task { await loadDirectory() }
                                } label: {
                                    Image(systemName: "chevron.right")
                                }
                                .buttonStyle(.borderless)
                            } else {
                                Button {
                                    Task { await download(entry) }
                                } label: {
                                    Image(systemName: "arrow.down.circle")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Download \(entry.name)")
                            }
                        }
                        .contextMenu {
                            if entry.path != "/" {
                                Button(role: .destructive) {
                                    Task { await remove(entry) }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }

            Section("Transfer status") {
                Text(status).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("SFTP")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingImporter = true
                } label: {
                    Label("Upload", systemImage: "arrow.up.doc")
                }
                .disabled(isLoading)
            }
            ToolbarItem(placement: .topBarLeading) {
                Button("Up") {
                    guard currentPath != "/" else { return }
                    currentPath = parentPath(of: currentPath)
                    Task { await loadDirectory() }
                }
                .disabled(currentPath == "/" || isLoading)
            }
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task { await upload(url) }
            case .failure(let error):
                report(error)
            }
        }
        .alert("SFTP operation failed", isPresented: $showingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "Unknown error")
        }
        .task { await loadDirectory() }
    }

    @MainActor
    private func loadDirectory() async {
        isLoading = true
        defer { isLoading = false }
        do {
            entries = try await client.listDirectory(at: currentPath)
                .sorted { lhs, rhs in
                    if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                }
            status = "Loaded \(entries.count) entries."
        } catch {
            report(error)
        }
    }

    @MainActor
    private func upload(_ source: URL) async {
        let didAccess = source.startAccessingSecurityScopedResource()
        defer { if didAccess { source.stopAccessingSecurityScopedResource() } }
        do {
            let destination = join(currentPath, source.lastPathComponent)
            try await client.upload(localFile: source, to: destination)
            status = "Uploaded \(source.lastPathComponent)."
            await loadDirectory()
        } catch {
            report(error)
        }
    }

    @MainActor
    private func download(_ entry: SFTPEntry) async {
        do {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let destination = documents.appendingPathComponent(entry.name)
            try await client.download(remotePath: entry.path, to: destination)
            status = "Downloaded to Files → On My iPhone → ITermux: \(entry.name)"
        } catch {
            report(error)
        }
    }

    @MainActor
    private func remove(_ entry: SFTPEntry) async {
        do {
            try await client.remove(remotePath: entry.path, isDirectory: entry.isDirectory)
            status = "Deleted \(entry.name)."
            await loadDirectory()
        } catch {
            report(error)
        }
    }

    @MainActor
    private func report(_ error: Error) {
        errorMessage = error.localizedDescription
        showingError = true
        status = "Operation failed."
    }

    private func parentPath(of path: String) -> String {
        let trimmed = path.hasSuffix("/") ? String(path.dropLast()) : path
        let parent = (trimmed as NSString).deletingLastPathComponent
        return parent.isEmpty ? "/" : parent
    }

    private func join(_ base: String, _ name: String) -> String {
        base == "/" ? "/\(name)" : "\(base)/\(name)"
    }
}
