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
                    try fileManager.moveItem(at: sourceURL, to: destinationURL)
                    if currentDirectory.path == sourceURL.path { currentDirectory = rootURL }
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
                try fileManager.removeItem(at: target)
                if currentDirectory.path == target.path || currentDirectory.path.hasPrefix(target.path + "/") {
                    currentDirectory = rootURL
                }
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
