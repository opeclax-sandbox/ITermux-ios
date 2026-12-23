import Foundation

public struct CommandResult: Equatable, Sendable {
    public let output: [String]
    public let error: String?
    public let shouldClear: Bool
    public let exitCode: Int32

    public init(output: [String] = [], error: String? = nil, shouldClear: Bool = false, exitCode: Int32 = 0) {
        self.output = output
        self.error = error
        self.shouldClear = shouldClear
        self.exitCode = exitCode
    }
}

public struct RuntimeFileEntry: Identifiable, Equatable, Sendable {
    public let url: URL
    public let isDirectory: Bool
    public let byteCount: Int64
    public let modifiedAt: Date?

    public var id: String { url.path }
    public var name: String { url.lastPathComponent }
}

/// Offline command runtime. All filesystem access is confined to rootURL.
/// This is a built-in command interpreter, not a Linux shell or POSIX environment.
@MainActor
public final class LocalRuntime {
    public let rootURL: URL
    private(set) public var currentDirectory: URL
    private let fileManager: FileManager

    public init(rootURL: URL? = nil, fileManager: FileManager = .default) throws {
        self.fileManager = fileManager
        let base = rootURL ?? fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ITermux", isDirectory: true)
        try fileManager.createDirectory(at: base, withIntermediateDirectories: true)
        self.rootURL = base.standardizedFileURL.resolvingSymlinksInPath()
        self.currentDirectory = self.rootURL
    }

    public var promptPath: String {
        let relative = currentDirectory.path.replacingOccurrences(of: rootURL.path, with: "")
        return relative.isEmpty ? "/" : relative
    }

    // MARK: - Shared sandbox filesystem API

    /// Bounds import/export memory use on the iPhone UI process.
    public static let maxFileTransferBytes: Int = 20 * 1024 * 1024

    public func listDirectory(at directory: URL? = nil) throws -> [RuntimeFileEntry] {
        let target = try validatedURL(directory ?? currentDirectory)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw RuntimeError.notDirectory(target.path)
        }
        let urls = try fileManager.contentsOfDirectory(
            at: target,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )
        var entries: [RuntimeFileEntry] = []
        for url in urls {
            // Do not expose symlinks in the browser: even an in-sandbox link can
            // alias another entry, while an escaping link must never be traversed.
            let linkValues = try url.resourceValues(forKeys: [.isSymbolicLinkKey])
            guard linkValues.isSymbolicLink != true else { continue }

            let safeURL = try validatedURL(url)
            let values = try safeURL.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
            entries.append(RuntimeFileEntry(
                url: safeURL,
                isDirectory: values.isDirectory ?? false,
                byteCount: Int64(values.fileSize ?? 0),
                modifiedAt: values.contentModificationDate
            ))
        }
        return entries.sorted {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    public func changeDirectory(to directory: URL) throws {
        let target = try validatedURL(directory)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw RuntimeError.notDirectory(target.path)
        }
        currentDirectory = target
    }

    public func createFile(named name: String, in directory: URL) throws {
        let parent = try validatedURL(directory)
        let target = try childURL(named: name, in: parent)
        guard !fileManager.fileExists(atPath: target.path) else {
            throw RuntimeError.operationFailed("an item with this name already exists")
        }
        guard fileManager.createFile(atPath: target.path, contents: Data()) else {
            throw RuntimeError.operationFailed("could not create file")
        }
    }

    public func createDirectory(named name: String, in directory: URL) throws {
        let parent = try validatedURL(directory)
        let target = try childURL(named: name, in: parent)
        try fileManager.createDirectory(at: target, withIntermediateDirectories: false)
    }

    public func renameItem(at url: URL, to newName: String) throws {
        let source = try validatedURL(url)
        guard source != rootURL else { throw RuntimeError.operationFailed("cannot rename the sandbox root") }
        let destination = try childURL(named: newName, in: source.deletingLastPathComponent())
        try moveItem(at: source, to: destination)
    }

    /// Move an item within the sandbox and keep the active working directory valid.
    public func moveItem(at sourceURL: URL, to destinationURL: URL) throws {
        let source = try validatedURL(sourceURL)
        let destinationParent = try validatedURL(destinationURL.deletingLastPathComponent())
        let destination = try validatedURL(destinationURL)
        guard source != rootURL else { throw RuntimeError.operationFailed("cannot move the sandbox root") }
        var parentIsDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: destinationParent.path, isDirectory: &parentIsDirectory),
              parentIsDirectory.boolValue else {
            throw RuntimeError.notDirectory(destinationParent.path)
        }
        guard !fileManager.fileExists(atPath: destination.path) else {
            throw RuntimeError.operationFailed("an item with this name already exists")
        }
        guard !destination.path.hasPrefix(source.path + "/") else {
            throw RuntimeError.operationFailed("cannot move a directory into itself")
        }

        try fileManager.moveItem(at: source, to: destination)
        if currentDirectory == source {
            currentDirectory = destination
        } else if currentDirectory.path.hasPrefix(source.path + "/") {
            let suffix = String(currentDirectory.path.dropFirst(source.path.count + 1))
            currentDirectory = destination.appendingPathComponent(suffix, isDirectory: true)
        }
    }

    public func removeItem(at url: URL) throws {
        let target = try validatedURL(url)
        guard target != rootURL else { throw RuntimeError.operationFailed("refusing to remove the local root") }
        try fileManager.removeItem(at: target)
        if currentDirectory == target || currentDirectory.path.hasPrefix(target.path + "/") {
            currentDirectory = rootURL
        }
    }

    /// Reads a regular file only after resolving it inside the app-owned sandbox.
    public func readFileData(at url: URL) throws -> Data {
        let target = try validatedURL(url)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            throw RuntimeError.operationFailed("select a file to export")
        }
        let attributes = try fileManager.attributesOfItem(atPath: target.path)
        let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
        guard size <= Self.maxFileTransferBytes else {
            throw RuntimeError.operationFailed("file exceeds the 20 MB transfer limit")
        }
        return try Data(contentsOf: target, options: .mappedIfSafe)
    }

    /// Imports bytes into the shared LocalRuntime filesystem without exposing an arbitrary path.
    public func writeFileData(_ data: Data, named name: String, in directory: URL) throws {
        guard data.count <= Self.maxFileTransferBytes else {
            throw RuntimeError.operationFailed("file exceeds the 20 MB transfer limit")
        }
        let parent = try validatedURL(directory)
        let target = try childURL(named: name, in: parent)
        guard !fileManager.fileExists(atPath: target.path) else {
            throw RuntimeError.operationFailed("an item with this name already exists")
        }
        guard fileManager.createFile(atPath: target.path, contents: data) else {
            throw RuntimeError.operationFailed("could not import file")
        }
    }

    public func readTextFile(at url: URL) throws -> String {
        let target = try validatedURL(url)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            throw RuntimeError.operationFailed("select a file to read")
        }
        let data = try Data(contentsOf: target)
        guard let text = String(data: data, encoding: .utf8) else {
            throw RuntimeError.operationFailed("file is not valid UTF-8 text")
        }
        return text
    }

    public func writeTextFile(_ text: String, at url: URL) throws {
        let target = try validatedURL(url)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            throw RuntimeError.operationFailed("select an existing file to edit")
        }
        try Data(text.utf8).write(to: target, options: .atomic)
    }

    private func childURL(named name: String, in parent: URL) throws -> URL {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != ".", trimmed != "..",
              !trimmed.contains("/"), !trimmed.contains("\\") else {
            throw RuntimeError.operationFailed("enter a valid single file or folder name")
        }
        return try validatedURL(parent.appendingPathComponent(trimmed))
    }

    private func validatedURL(_ url: URL) throws -> URL {
        let candidate = url.standardizedFileURL.resolvingSymlinksInPath()
        let rootPath = rootURL.path
        guard candidate.path == rootPath || candidate.path.hasPrefix(rootPath + "/") else {
            throw RuntimeError.outsideSandbox
        }
        return candidate
    }

    public func execute(_ source: String) -> CommandResult {
        let arguments: [String]
        do {
            arguments = try CommandParser.tokenize(source)
        } catch {
            return CommandResult(error: "parse error: \(error.localizedDescription)", exitCode: 2)
        }
        guard let command = arguments.first else { return CommandResult() }
        let args = Array(arguments.dropFirst())

        do {
            switch command {
            case "help":
                return CommandResult(output: [
                    "Built-in commands:",
                    "  help                 Show this help",
                    "  pwd                  Print working directory",
                    "  ls [path]            List directory contents",
                    "  cd [path]            Change working directory",
                    "  mkdir <path>         Create a directory",
                    "  touch <path>         Create an empty file",
                    "  cat <path>           Print a text file",
                    "  echo <text...>       Print text",
                    "  cp <src> <dst>       Copy a file or directory",
                    "  mv <src> <dst>       Move a file or directory",
                    "  rm [-r] <path>       Remove a file (or directory with -r)",
                    "  clear                Clear terminal output",
                    "",
                    "Local mode is sandboxed; it is not a full Linux/POSIX shell."
                ])
            case "pwd":
                return CommandResult(output: [promptPath])
            case "ls":
                guard args.count <= 1 else { throw RuntimeError.usage("ls [path]") }
                let target = try resolve(args.first ?? ".")
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory) else {
                    throw RuntimeError.notFound(target.lastPathComponent)
                }
                guard isDirectory.boolValue else { return CommandResult(output: [target.lastPathComponent]) }
                let names = try fileManager.contentsOfDirectory(atPath: target.path).sorted()
                return CommandResult(output: names.isEmpty ? [] : names)
            case "cd":
                guard args.count <= 1 else { throw RuntimeError.usage("cd [path]") }
                let target = try resolve(args.first ?? "~")
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                    throw RuntimeError.notDirectory(target.path)
                }
                currentDirectory = target
                return CommandResult()
            case "mkdir":
                guard args.count == 1, let path = args.first else { throw RuntimeError.usage("mkdir <path>") }
                let target = try resolve(path)
                try fileManager.createDirectory(at: target, withIntermediateDirectories: false)
                return CommandResult()
            case "touch":
                guard args.count == 1, let path = args.first else { throw RuntimeError.usage("touch <path>") }
                let target = try resolve(path)
                if !fileManager.fileExists(atPath: target.path) {
                    guard fileManager.createFile(atPath: target.path, contents: Data()) else {
                        throw RuntimeError.operationFailed("could not create file")
                    }
                }
                return CommandResult()
            case "cat":
                guard args.count == 1, let path = args.first else { throw RuntimeError.usage("cat <path>") }
                let target = try resolve(path)
                let data = try Data(contentsOf: target)
                guard let text = String(data: data, encoding: .utf8) else {
                    throw RuntimeError.operationFailed("file is not valid UTF-8 text")
                }
                return CommandResult(output: text.components(separatedBy: .newlines))
            case "echo":
                return CommandResult(output: [args.joined(separator: " ")])
            case "cp", "mv":
                guard args.count == 2 else { throw RuntimeError.usage("\(command) <source> <destination>") }
                let sourceURL = try resolve(args[0])
                let destinationURL = try resolve(args[1])
                guard fileManager.fileExists(atPath: sourceURL.path) else { throw RuntimeError.notFound(args[0]) }
                if command == "cp" {
                    try fileManager.copyItem(at: sourceURL, to: destinationURL)
                } else {
                    try moveItem(at: sourceURL, to: destinationURL)
                }
                return CommandResult()
            case "rm":
                let recursive = args.first == "-r"
                let pathArgs = recursive ? Array(args.dropFirst()) : args
                guard pathArgs.count == 1, let path = pathArgs.first else { throw RuntimeError.usage("rm [-r] <path>") }
                let target = try resolve(path)
                guard target != rootURL else { throw RuntimeError.operationFailed("refusing to remove the local root") }
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: target.path, isDirectory: &isDirectory) else {
                    throw RuntimeError.notFound(path)
                }
                if isDirectory.boolValue && !recursive {
                    throw RuntimeError.operationFailed("is a directory; use rm -r <path>")
                }
                try removeItem(at: target)
                return CommandResult()
            case "clear":
                return CommandResult(shouldClear: true)
            default:
                return CommandResult(error: "\(command): command not found (try 'help')", exitCode: 127)
            }
        } catch {
            return CommandResult(error: Self.message(for: error), exitCode: 1)
        }
    }

    private func resolve(_ input: String) throws -> URL {
        let relativePath: String
        if input == "~" {
            relativePath = ""
        } else if input.hasPrefix("~/") {
            relativePath = String(input.dropFirst(2))
        } else if input.hasPrefix("/") {
            relativePath = String(input.drop(while: { $0 == "/" }))
        } else {
            relativePath = currentDirectory.path == rootURL.path
                ? input
                : String(currentDirectory.path.dropFirst(rootURL.path.count + 1)) + "/" + input
        }

        let candidate = rootURL.appendingPathComponent(relativePath).standardizedFileURL.resolvingSymlinksInPath()
        let rootPath = rootURL.path
        guard candidate.path == rootPath || candidate.path.hasPrefix(rootPath + "/") else {
            throw RuntimeError.outsideSandbox
        }
        return candidate
    }

    private static func message(for error: Error) -> String {
        if let runtimeError = error as? RuntimeError { return runtimeError.localizedDescription }
        return error.localizedDescription
    }
}

private enum RuntimeError: LocalizedError {
    case usage(String)
    case notFound(String)
    case notDirectory(String)
    case outsideSandbox
    case operationFailed(String)

    var errorDescription: String? {
        switch self {
        case .usage(let text): return "usage: \(text)"
        case .notFound(let path): return "not found: \(path)"
        case .notDirectory(let path): return "not a directory: \(path)"
        case .outsideSandbox: return "permission denied: path is outside the ITermux sandbox"
        case .operationFailed(let text): return text
        }
    }
}
