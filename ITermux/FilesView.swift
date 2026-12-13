import SwiftUI
import ITermuxCore

private enum FilesCreateKind: String, Identifiable {
    case file = "New file"
    case folder = "New folder"
    var id: String { rawValue }
}

struct FilesView: View {
    @EnvironmentObject private var engine: TerminalEngine
    @State private var directory: URL?
    @State private var entries: [RuntimeFileEntry] = []
    @State private var createKind: FilesCreateKind?
    @State private var itemName = ""
    @State private var renameTarget: RuntimeFileEntry?
    @State private var deleteTarget: RuntimeFileEntry?
    @State private var editor: FileEditorDocument?
    @State private var errorMessage: String?

    private var currentDirectory: URL { directory ?? engine.runtime.rootURL }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield").foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ITermux sandbox").font(.subheadline.weight(.semibold))
                            Text(relativePath).font(.caption.monospaced()).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(entries.count) items").font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    if currentDirectory != engine.runtime.rootURL {
                        Button {
                            navigate(to: currentDirectory.deletingLastPathComponent())
                        } label: {
                            Label("Parent folder", systemImage: "arrow.up.folder")
                        }
                    }
                }

                Section("Files") {
                    if entries.isEmpty {
                        ContentUnavailableView(
                            "Folder is empty",
                            systemImage: "folder",
                            description: Text("Create a file or folder, or run touch/mkdir in Terminal.")
                        )
                    }
                    ForEach(entries) { entry in
                        fileRow(entry)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Files")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        navigate(to: engine.runtime.rootURL)
                    } label: {
                        Image(systemName: "house")
                    }
                    .accessibilityLabel("Sandbox root")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(action: reload) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Refresh files")
                    Menu {
                        Button("New file", systemImage: "doc.badge.plus") { beginCreate(.file) }
                        Button("New folder", systemImage: "folder.badge.plus") { beginCreate(.folder) }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Create file or folder")
                }
            }
            .onAppear {
                directory = engine.runtime.currentDirectory
                reload()
            }
            .onChange(of: engine.runtime.promptPath) { _, _ in
                directory = engine.runtime.currentDirectory
                reload()
            }
            // Terminal commands can create, remove, or rename entries while this tab
            // remains mounted. Refresh on output changes so Files reflects the same runtime.
            .onChange(of: engine.lines.count) { _, _ in
                directory = engine.runtime.currentDirectory
                reload()
            }
            .alert(createKind?.rawValue ?? "Rename item", isPresented: nameAlertPresented) {
                TextField("Name", text: $itemName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Cancel", role: .cancel) {
                    createKind = nil
                    renameTarget = nil
                    itemName = ""
                }
                Button("Save") { commitNameChange() }
            } message: {
                Text("Names must be a single file or folder name.")
            }
            .confirmationDialog(
                "Delete \(deleteTarget?.name ?? "item")?",
                isPresented: Binding(
                    get: { deleteTarget != nil },
                    set: { if !$0 { deleteTarget = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { confirmDelete() }
                Button("Cancel", role: .cancel) { deleteTarget = nil }
            } message: {
                Text("This permanently removes the selected item from the ITermux sandbox.")
            }
            .sheet(item: $editor) { document in
                FileEditorView(document: document) { updatedText in
                    do {
                        try engine.runtime.writeTextFile(updatedText, at: document.url)
                        reload()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
            }
            .alert("Files error", isPresented: errorAlertPresented) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var relativePath: String {
        let root = engine.runtime.rootURL.path
        let path = currentDirectory.path
        return path == root ? "/" : "/" + String(path.dropFirst(root.count + 1))
    }

    private var nameAlertPresented: Binding<Bool> {
        Binding(
            get: { createKind != nil || renameTarget != nil },
            set: { if !$0 { createKind = nil; renameTarget = nil } }
        )
    }

    private var errorAlertPresented: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private func fileRow(_ entry: RuntimeFileEntry) -> some View {
        Button {
            if entry.isDirectory {
                navigate(to: entry.url)
            } else {
                openFile(entry)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: entry.isDirectory ? "folder.fill" : "doc.text")
                    .font(.system(size: 19))
                    .foregroundStyle(entry.isDirectory ? .orange : .green)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.name).font(.body.weight(.medium)).foregroundStyle(.primary)
                    Text(entry.isDirectory ? "Folder" : formattedSize(entry.byteCount))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if entry.isDirectory {
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if !entry.isDirectory {
                Button("Open", systemImage: "doc.text.magnifyingglass") { openFile(entry) }
            }
            Button("Rename", systemImage: "pencil") {
                renameTarget = entry
                itemName = entry.name
            }
            Button("Delete", systemImage: "trash", role: .destructive) { deleteTarget = entry }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { deleteTarget = entry } label: {
                Label("Delete", systemImage: "trash")
            }
            Button { renameTarget = entry; itemName = entry.name } label: {
                Label("Rename", systemImage: "pencil")
            }
            .tint(.orange)
        }
    }

    private func beginCreate(_ kind: FilesCreateKind) {
        createKind = kind
        itemName = ""
    }

    private func commitNameChange() {
        do {
            if let kind = createKind {
                switch kind {
                case .file: try engine.runtime.createFile(named: itemName, in: currentDirectory)
                case .folder: try engine.runtime.createDirectory(named: itemName, in: currentDirectory)
                }
            } else if let target = renameTarget {
                try engine.runtime.renameItem(at: target.url, to: itemName)
            }
            createKind = nil
            renameTarget = nil
            itemName = ""
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func confirmDelete() {
        guard let target = deleteTarget else { return }
        do {
            try engine.runtime.removeItem(at: target.url)
            deleteTarget = nil
            directory = engine.runtime.currentDirectory
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func navigate(to url: URL) {
        do {
            try engine.runtime.changeDirectory(to: url)
            directory = engine.runtime.currentDirectory
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func openFile(_ entry: RuntimeFileEntry) {
        do {
            editor = FileEditorDocument(url: entry.url, text: try engine.runtime.readTextFile(at: entry.url))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reload() {
        do {
            entries = try engine.runtime.listDirectory(at: currentDirectory)
        } catch {
            errorMessage = error.localizedDescription
            entries = []
        }
    }

    private func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private struct FileEditorDocument: Identifiable {
    let url: URL
    var text: String
    var id: String { url.path }
}

private struct FileEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let document: FileEditorDocument
    let onSave: (String) -> Void
    @State private var text: String

    init(document: FileEditorDocument, onSave: @escaping (String) -> Void) {
        self.document = document
        self.onSave = onSave
        _text = State(initialValue: document.text)
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .padding(8)
                .navigationTitle(document.url.lastPathComponent)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            onSave(text)
                            dismiss()
                        }
                    }
                }
        }
        .preferredColorScheme(.dark)
    }
}
