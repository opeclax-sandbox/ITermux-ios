import Foundation

/// Dispatches the ITermux MCP Agent's tool calls into the existing app runtime.
/// This is an in-process adapter, not a network listener or a POSIX shell.
@MainActor
public final class MCPRuntimeToolRouter {
    public typealias ApprovalHandler = @MainActor (_ toolName: String, _ summary: String) async -> Bool

    private struct Session {
        let id: String
        let createdAt: Date
        var output: [String] = []
        var exitCode: Int32 = 0
    }

    private let runtime: LocalRuntime
    private let approvalHandler: ApprovalHandler
    private var sessions: [String: Session] = [:]
    private var runtimeEnabled = true

    private let defaultSessionID = "default"
    private let maximumSessions = 16
    private let maximumCommandLength = 4_096
    private let maximumFileBytes = 1_048_576
    private let maximumOutputLines = 1_000

    public init(runtime: LocalRuntime, approvalHandler: @escaping ApprovalHandler = { _, _ in false }) {
        self.runtime = runtime
        self.approvalHandler = approvalHandler
        sessions["default"] = Session(id: "default", createdAt: Date())
    }

    /// Tool schemas are intentionally kept in ITermuxCore so the app bridge and
    /// the separately packaged MCP server can be checked against the same names.
    public static let toolDefinitions: [MCPTool] = [
        tool("terminal_execute", "Execute one ITermux built-in command. This is not Bash or a POSIX shell.", ["command": stringField("A single built-in ITermux command."), "session_id": stringField("Optional logical session ID.")], required: ["command"]),
        tool("terminal_create_session", "Create a logical terminal output session. Sessions share the LocalRuntime working directory.", [:]),
        tool("terminal_list_sessions", "List active logical terminal sessions.", [:]),
        tool("terminal_close_session", "Close a logical terminal session.", ["session_id": stringField("Session ID.")], required: ["session_id"]),
        tool("terminal_get_output", "Read buffered output from a logical terminal session.", ["session_id": stringField("Session ID."), "offset": numberField("Zero-based output line offset.")], required: ["session_id"]),
        tool("file_list", "List entries inside the ITermux sandbox.", ["path": stringField("Sandbox-relative path; defaults to /.")]),
        tool("file_read", "Read a UTF-8 text file inside the ITermux sandbox (maximum 1 MiB).", ["path": stringField("Sandbox-relative file path.")], required: ["path"]),
        tool("file_write", "Overwrite an existing UTF-8 text file after user approval (maximum 1 MiB).", ["path": stringField("Sandbox-relative file path."), "content": stringField("New UTF-8 file contents.")], required: ["path", "content"]),
        tool("file_create", "Create an empty file inside the ITermux sandbox after user approval.", ["path": stringField("Sandbox-relative file path.")], required: ["path"]),
        tool("file_delete", "Delete an item inside the ITermux sandbox after user approval.", ["path": stringField("Sandbox-relative file path.")], required: ["path"]),
        tool("file_rename", "Rename an item inside the ITermux sandbox after user approval.", ["path": stringField("Current sandbox-relative path."), "new_name": stringField("New single-component name.")], required: ["path", "new_name"]),
        tool("runtime_status", "Report whether the in-app LocalRuntime bridge is enabled.", [:]),
        tool("runtime_start", "Enable tool dispatch to the existing in-app LocalRuntime.", [:]),
        tool("runtime_stop", "Disable tool dispatch without terminating the app-owned LocalRuntime.", [:]),
        tool("runtime_list_packages", "Package enumeration is unavailable because LocalRuntime has no package manager.", [:]),
        tool("system_info", "Return non-sensitive ITermux process and OS information.", [:]),
        tool("system_environment", "Return an allowlisted, secret-free runtime environment summary.", [:]),
        tool("network_status", "Network path monitoring is not implemented in this runtime adapter.", [:])
    ]

    public func listTools() -> [MCPTool] { Self.toolDefinitions }

    public func callTool(name: String, arguments: [String: MCPJSONValue]) async -> MCPToolCallResult {
        guard runtimeEnabled || name == "runtime_status" || name == "runtime_start" else {
            return failure("Runtime bridge is stopped. Call runtime_start first.")
        }

        do {
            switch name {
            case "terminal_execute":
                let command = try requiredString("command", in: arguments)
                guard !command.isEmpty, command.count <= maximumCommandLength,
                      !command.contains("\n"), !command.contains("\r") else {
                    return failure("Command must be a single line of at most 4096 characters.")
                }
                let sessionID = arguments["session_id"]?.stringValue ?? defaultSessionID
                guard sessions[sessionID] != nil else { return failure("Unknown terminal session.") }
                let firstToken = command.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
                if ["mkdir", "touch", "cp", "mv", "rm"].contains(firstToken) {
                    guard await approvalHandler(name, "Run mutating built-in command: \(firstToken)") else {
                        return failure("User approval was not granted.")
                    }
                }
                let result = runtime.execute(command)
                var lines = result.output
                if let error = result.error { lines.append(error) }
                append(lines, to: sessionID)
                sessions[sessionID]?.exitCode = result.exitCode
                return success(.object([
                    "session_id": .string(sessionID),
                    "output": .array(lines.map(MCPJSONValue.string)),
                    "exit_code": .number(Double(result.exitCode)),
                    "cwd": .string(runtime.promptPath)
                ]))

            case "terminal_create_session":
                guard sessions.count < maximumSessions else { return failure("Session limit reached.") }
                let id = UUID().uuidString.lowercased()
                sessions[id] = Session(id: id, createdAt: Date())
                return success(.object(["session_id": .string(id), "cwd": .string(runtime.promptPath)]))

            case "terminal_list_sessions":
                let items = sessions.values.sorted { $0.createdAt < $1.createdAt }.map { session in
                    MCPJSONValue.object([
                        "session_id": .string(session.id),
                        "created_at": .string(ISO8601DateFormatter().string(from: session.createdAt)),
                        "exit_code": .number(Double(session.exitCode)),
                        "cwd": .string(runtime.promptPath)
                    ])
                }
                return success(.object(["sessions": .array(items)]))

            case "terminal_close_session":
                let id = try requiredString("session_id", in: arguments)
                guard id != defaultSessionID else { return failure("The default terminal session cannot be closed.") }
                guard sessions.removeValue(forKey: id) != nil else { return failure("Unknown terminal session.") }
                return success(.object(["closed": .bool(true), "session_id": .string(id)]))

            case "terminal_get_output":
                let id = try requiredString("session_id", in: arguments)
                guard let session = sessions[id] else { return failure("Unknown terminal session.") }
                let offset = max(0, Int(arguments["offset"]?.numberValue ?? 0))
                let lines = Array(session.output.dropFirst(min(offset, session.output.count)))
                return success(.object([
                    "session_id": .string(id),
                    "offset": .number(Double(offset)),
                    "output": .array(lines.map(MCPJSONValue.string)),
                    "exit_code": .number(Double(session.exitCode))
                ]))

            case "file_list":
                let path = arguments["path"]?.stringValue ?? "/"
                let directory = try sandboxURL(path)
                let entries = try runtime.listDirectory(at: directory).map { entry in
                    MCPJSONValue.object([
                        "name": .string(entry.name),
                        "path": .string(relativePath(entry.url)),
                        "is_directory": .bool(entry.isDirectory),
                        "size_bytes": .number(Double(entry.byteCount))
                    ])
                }
                return success(.object(["path": .string(path), "entries": .array(entries)]))

            case "file_read":
                let path = try requiredString("path", in: arguments)
                let url = try sandboxURL(path)
                let values = try url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
                guard values.isDirectory != true, (values.fileSize ?? 0) <= maximumFileBytes else {
                    return failure("File must be a regular text file no larger than 1 MiB.")
                }
                return success(.object(["path": .string(path), "content": .string(try runtime.readTextFile(at: url))]))

            case "file_write":
                let path = try requiredString("path", in: arguments)
                let content = try requiredString("content", in: arguments)
                guard content.utf8.count <= maximumFileBytes else { return failure("File content exceeds the 1 MiB limit.") }
                guard await approvalHandler(name, "Overwrite file: \(path)") else { return failure("User approval was not granted.") }
                try runtime.writeTextFile(content, at: sandboxURL(path))
                return success(.object(["written": .bool(true), "path": .string(path), "bytes": .number(Double(content.utf8.count))]))

            case "file_create":
                let path = try requiredString("path", in: arguments)
                guard await approvalHandler(name, "Create file: \(path)") else { return failure("User approval was not granted.") }
                let url = try sandboxURL(path)
                try runtime.createFile(named: url.lastPathComponent, in: url.deletingLastPathComponent())
                return success(.object(["created": .bool(true), "path": .string(path)]))

            case "file_delete":
                let path = try requiredString("path", in: arguments)
                guard await approvalHandler(name, "Permanently delete: \(path)") else { return failure("User approval was not granted.") }
                try runtime.removeItem(at: sandboxURL(path))
                return success(.object(["deleted": .bool(true), "path": .string(path)]))

            case "file_rename":
                let path = try requiredString("path", in: arguments)
                let newName = try requiredString("new_name", in: arguments)
                guard await approvalHandler(name, "Rename \(path) to \(newName)") else { return failure("User approval was not granted.") }
                try runtime.renameItem(at: sandboxURL(path), to: newName)
                return success(.object(["renamed": .bool(true), "path": .string(path), "new_name": .string(newName)]))

            case "runtime_status":
                return success(.object([
                    "enabled": .bool(runtimeEnabled),
                    "mode": .string("offline-built-in-command-interpreter"),
                    "cwd": .string(runtime.promptPath),
                    "package_manager": .null,
                    "pty": .bool(false)
                ]))

            case "runtime_start":
                runtimeEnabled = true
                return success(.object(["enabled": .bool(true), "note": .string("Tool dispatch enabled; the app-owned LocalRuntime was already initialized.")]))

            case "runtime_stop":
                runtimeEnabled = false
                return success(.object(["enabled": .bool(false), "note": .string("Tool dispatch disabled; the app-owned LocalRuntime was not terminated.")]))

            case "runtime_list_packages":
                return failure("Unsupported: ITermux LocalRuntime has no package manager.")

            case "system_info":
                let version = ProcessInfo.processInfo.operatingSystemVersion
                return success(.object([
                    "platform": .string("Apple operating system"),
                    "os_version": .string("\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"),
                    "runtime": .string("ITermux LocalRuntime"),
                    "pty_available": .bool(false)
                ]))

            case "system_environment":
                return success(.object([
                    "runtime_mode": .string("offline-built-in-command-interpreter"),
                    "sandbox": .string("app-container/ITermux"),
                    "secret_values_exposed": .bool(false),
                    "environment_variables_exposed": .array([])
                ]))

            case "network_status":
                return failure("Unsupported: network path monitoring is not implemented in this adapter.")

            default:
                return failure("Unknown ITermux tool: \(name)")
            }
        } catch {
            return failure(error.localizedDescription)
        }
    }

    private func append(_ lines: [String], to sessionID: String) {
        guard var session = sessions[sessionID] else { return }
        session.output.append(contentsOf: lines.map { String($0.prefix(8_192)) })
        if session.output.count > maximumOutputLines {
            session.output.removeFirst(session.output.count - maximumOutputLines)
        }
        sessions[sessionID] = session
    }

    private func sandboxURL(_ input: String) throws -> URL {
        guard !input.isEmpty, !input.contains("\\") else { throw RouterError.invalidPath }
        let relative = input.hasPrefix("/") ? String(input.drop(while: { $0 == "/" })) : input
        let candidate = runtime.rootURL.appendingPathComponent(relative).standardizedFileURL.resolvingSymlinksInPath()
        let root = runtime.rootURL.standardizedFileURL.resolvingSymlinksInPath().path
        guard candidate.path == root || candidate.path.hasPrefix(root + "/") else { throw RouterError.invalidPath }
        return candidate
    }

    private func relativePath(_ url: URL) -> String {
        let root = runtime.rootURL.path
        return url.path == root ? "/" : "/" + String(url.path.dropFirst(root.count + 1))
    }

    private func requiredString(_ key: String, in arguments: [String: MCPJSONValue]) throws -> String {
        guard let value = arguments[key]?.stringValue, !value.isEmpty else { throw RouterError.missingArgument(key) }
        return value
    }

    private func success(_ value: MCPJSONValue) -> MCPToolCallResult {
        let text = (try? JSONEncoder().encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return MCPToolCallResult(
            content: [.object(["type": .string("text"), "text": .string(text)])],
            isError: false,
            structuredContent: value
        )
    }

    private func failure(_ message: String) -> MCPToolCallResult {
        MCPToolCallResult(
            content: [.object(["type": .string("text"), "text": .string(message)])],
            isError: true,
            structuredContent: .object(["error": .string(message)])
        )
    }

    private enum RouterError: LocalizedError {
        case invalidPath
        case missingArgument(String)

        var errorDescription: String? {
            switch self {
            case .invalidPath: return "Invalid path: access must remain inside the ITermux sandbox."
            case .missingArgument(let name): return "Missing required argument: \(name)."
            }
        }
    }

    private static func tool(
        _ name: String,
        _ description: String,
        _ properties: [String: MCPJSONValue],
        required: [String] = []
    ) -> MCPTool {
        let schema: MCPJSONValue = .object([
            "type": .string("object"),
            "properties": .object(properties),
            "required": .array(required.map(MCPJSONValue.string)),
            "additionalProperties": .bool(false)
        ])
        return MCPTool(name: name, description: description, inputSchema: schema)
    }

    private static func stringField(_ description: String) -> MCPJSONValue {
        .object(["type": .string("string"), "description": .string(description)])
    }

    private static func numberField(_ description: String) -> MCPJSONValue {
        .object(["type": .string("integer"), "minimum": .number(0), "description": .string(description)])
    }
}

private extension MCPJSONValue {
    var numberValue: Double? {
        if case .number(let value) = self { return value }
        return nil
    }
}
