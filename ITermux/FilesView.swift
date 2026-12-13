import SwiftUI
import UniformTypeIdentifiers
import ITermuxCore

private enum FilesCreateKind: String, Identifiable {
    case file = "New file"
    case folder = "New folder"
    var id: String { rawValue }
}

private struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.data, .plainText, .item] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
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
    @State private var importing = false
    @State private var exporting = false
    @State private var exportDocument = ExportedFile(data: Data())
    @State private var exportName = "export"

    private let background = Color(red: 0.015, green: 0.018, blue: 0.023)
    private let surface = Color(red: 0.035, green: 0.039, blue: 0.047)
    private let line = Color.white.opacity(0.19)
    private var currentDirectory: URL { directory ?? engine.runtime.rootURL }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar
                pathBar
                actionBar
                Rectangle().fill(line).frame(height: 1)
                if entries.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(entries) { entry in fileRow(entry) }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                footer
            }
            .background(background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { directory = engine.runtime.currentDirectory; reload() }
            .onChange(of: engine.runtime.promptPath) { _, _ in
                directory = engine.runtime.currentDirectory
                reload()
            }
            .onChange(of: engine.lines.count) { _, _ in
                directory = engine.runtime.currentDirectory
                reload()
            }
            .alert(createKind?.rawValue ?? "Rename item", isPresented: nameAlertPresented) {
                TextField("Name", text: $itemName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Cancel", role: .cancel) { resetNameDialog() }
                Button("Save") { commitNameChange() }
            } message: { Text("Use a single file or folder name.") }
            .confirmationDialog("Delete \(deleteTarget?.name ?? "item")?", isPresented: Binding(
                get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }
            ), titleVisibility: .visible) {
                Button("Delete", role: .destructive) { confirmDelete() }
                Button("Cancel", role: .cancel) { deleteTarget = nil }
            } message: { Text("This permanently deletes the item from Documents/ITermux.") }
            .sheet(item: $editor) { document in
                FileEditorView(document: document) { text in
                    do { try engine.runtime.writeTextFile(text, at: document.url); reload() }
                    catch { errorMessage = error.localizedDescription }
                }
                .preferredColorScheme(.dark)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                importSelection(result)
            }
            .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .data, defaultFilename: exportName) { result in
                if case .failure(let error) = result,
                   (error as NSError).code != NSUserCancelledError {
                    errorMessage = error.localizedDescription
                }
                // Release the retained export buffer after success, failure, or cancellation.
                exportDocument = ExportedFile(data: Data())
                exportName = "export"
            }
            .alert("Files error", isPresented: errorAlertPresented) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ITERMUX").font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(2.2).foregroundStyle(.white.opacity(0.55))
                Text("Files").font(.system(size: 30, weight: .semibold, design: .rounded)).foregroundStyle(.white)
            }
            Spacer()
            squareButton("arrow.clockwise", label: "Refresh") { reload() }
            squareButton("plus", label: "Create") { beginCreate(.file) }
        }
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 16)
    }

    private var pathBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill").font(.system(size: 10, weight: .semibold))
            Text("Documents / ITermux").font(.system(size: 11, weight: .medium, design: .monospaced))
            Text(relativePath).lineLimit(1).truncationMode(.middle)
                .font(.system(size: 11, design: .monospaced)).foregroundStyle(.white.opacity(0.55))
            Spacer(minLength: 0)
            Text("\(entries.count) ITEMS").font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(.white.opacity(0.42))
        }
        .foregroundStyle(.white.opacity(0.82))
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(surface)
        .overlay(alignment: .top) { Rectangle().fill(line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(line).frame(height: 1) }
        .padding(.horizontal, 16)
    }

    private var actionBar: some View {
        HStack(spacing: 8) {
            actionButton("IMPORT", icon: "square.and.arrow.down") { importing = true }
            actionButton("NEW FOLDER", icon: "folder.badge.plus") { beginCreate(.folder) }
            if currentDirectory != engine.runtime.rootURL {
                actionButton("UP", icon: "arrow.up") { navigate(to: currentDirectory.deletingLastPathComponent()) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder").font(.system(size: 34, weight: .ultraLight)).foregroundStyle(.white.opacity(0.45))
            Text("EMPTY DIRECTORY").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(1.4)
            Text("Import a file or create a folder to get started.")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.45)).multilineTextAlignment(.center)
            actionButton("CREATE FILE", icon: "plus") { beginCreate(.file) }.frame(maxWidth: 180)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .padding(30)
    }

    private func fileRow(_ entry: RuntimeFileEntry) -> some View {
        HStack(spacing: 12) {
            Image(systemName: entry.isDirectory ? "folder" : fileSymbol(entry.name))
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(entry.isDirectory ? .white : .white.opacity(0.68))
                .frame(width: 24)
            Button {
                if entry.isDirectory { navigate(to: entry.url) } else { openFile(entry) }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.name).font(.system(size: 13, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                    Text(entry.isDirectory ? "DIRECTORY" : formattedSize(entry.byteCount))
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .tracking(0.7).foregroundStyle(.white.opacity(0.42))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            if !entry.isDirectory {
                squareButton("square.and.arrow.up", label: "Export \(entry.name)", compact: true) { prepareExport(entry) }
            }
            Menu {
                if !entry.isDirectory { Button("Open", systemImage: "doc.text") { openFile(entry) } }
                Button("Rename", systemImage: "pencil") { renameTarget = entry; itemName = entry.name }
                Button("Delete", systemImage: "trash", role: .destructive) { deleteTarget = entry }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                    .frame(width: 34, height: 34)
                    .overlay(Rectangle().stroke(line, lineWidth: 1))
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(line).frame(height: 1) }
    }

    private var footer: some View {
        HStack {
            Text("LOCAL SANDBOX").tracking(1)
            Spacer()
            Text("SFTP NOT CONNECTED")
        }
        .font(.system(size: 9, weight: .semibold, design: .monospaced))
        .foregroundStyle(.white.opacity(0.35))
        .padding(.horizontal, 20).padding(.vertical, 13)
        .overlay(alignment: .top) { Rectangle().fill(line).frame(height: 1) }
    }

    private var relativePath: String {
        let root = engine.runtime.rootURL.path
        let path = currentDirectory.path
        return path == root ? "/" : "/" + String(path.dropFirst(root.count + 1))
    }

    private var nameAlertPresented: Binding<Bool> {
        Binding(get: { createKind != nil || renameTarget != nil }, set: { if !$0 { resetNameDialog() } })
    }
    private var errorAlertPresented: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private func squareButton(_ symbol: String, label: String, compact: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: compact ? 12 : 15, weight: .medium))
                .foregroundStyle(.white).frame(width: compact ? 34 : 42, height: compact ? 34 : 42)
                .background(surface).overlay(Rectangle().stroke(line, lineWidth: 1))
        }.buttonStyle(.plain).accessibilityLabel(label)
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(0.5).lineLimit(1)
            }
            .foregroundStyle(.white.opacity(0.9))
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(surface).overlay(Rectangle().stroke(line, lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func fileSymbol(_ name: String) -> String {
        switch URL(fileURLWithPath: name).pathExtension.lowercased() {
        case "swift": return "swift"
        case "png", "jpg", "jpeg", "heic", "gif": return "photo"
        case "pdf": return "doc.richtext"
        case "zip", "gz", "tar": return "doc.zipper"
        default: return "doc.text"
        }
    }
    private func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file).uppercased()
    }
    private func beginCreate(_ kind: FilesCreateKind) { createKind = kind; itemName = "" }
    private func resetNameDialog() { createKind = nil; renameTarget = nil; itemName = "" }

    private func commitNameChange() {
        do {
            if let kind = createKind {
                switch kind {
                case .file: try engine.runtime.createFile(named: itemName, in: currentDirectory)
                case .folder: try engine.runtime.createDirectory(named: itemName, in: currentDirectory)
                }
            } else if let target = renameTarget { try engine.runtime.renameItem(at: target.url, to: itemName) }
            resetNameDialog(); reload()
        } catch { errorMessage = error.localizedDescription }
    }
    private func confirmDelete() {
        guard let target = deleteTarget else { return }
        do { try engine.runtime.removeItem(at: target.url); deleteTarget = nil; directory = engine.runtime.currentDirectory; reload() }
        catch { errorMessage = error.localizedDescription }
    }
    private func navigate(to url: URL) {
        do { try engine.runtime.changeDirectory(to: url); directory = engine.runtime.currentDirectory; reload() }
        catch { errorMessage = error.localizedDescription }
    }
    private func openFile(_ entry: RuntimeFileEntry) {
        do { editor = FileEditorDocument(url: entry.url, text: try engine.runtime.readTextFile(at: entry.url)) }
        catch { errorMessage = error.localizedDescription }
    }
    private func reload() {
        do { entries = try engine.runtime.listDirectory(at: currentDirectory) }
        catch { errorMessage = error.localizedDescription; entries = [] }
    }
    private func importSelection(_ result: Result<[URL], Error>) {
        do {
            let urls = try result.get()
            guard let source = urls.first else { return }
            let access = source.startAccessingSecurityScopedResource()
            defer { if access { source.stopAccessingSecurityScopedResource() } }
            let values = try source.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true else {
                throw NSError(domain: "ITermuxFiles", code: 1, userInfo: [NSLocalizedDescriptionKey: "Only regular files can be imported."])
            }
            let size = values.fileSize ?? 0
            guard size <= LocalRuntime.maxFileTransferBytes else {
                throw NSError(domain: "ITermuxFiles", code: 2, userInfo: [NSLocalizedDescriptionKey: "File exceeds the 20 MB transfer limit."])
            }
            let data = try Data(contentsOf: source, options: .mappedIfSafe)
            try engine.runtime.writeFileData(data, named: source.lastPathComponent, in: currentDirectory)
            reload()
        } catch { errorMessage = error.localizedDescription }
    }
    private func prepareExport(_ entry: RuntimeFileEntry) {
        do {
            exportDocument = ExportedFile(data: try engine.runtime.readFileData(at: entry.url))
            exportName = entry.name
            exporting = true
        } catch { errorMessage = error.localizedDescription }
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
            VStack(spacing: 0) {
                Text(document.url.lastPathComponent.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1)
                    .foregroundStyle(.white.opacity(0.5)).frame(maxWidth: .infinity, alignment: .leading).padding(14)
                TextEditor(text: $text).font(.system(.body, design: .monospaced))
                    .scrollContentBackground(.hidden).background(Color.black).foregroundStyle(.white)
            }
            .background(Color.black)
            .navigationTitle("EDITOR").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("CLOSE") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("SAVE") { onSave(text); dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
