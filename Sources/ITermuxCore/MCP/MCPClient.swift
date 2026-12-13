import Foundation

public struct MCPServerInfo: Codable, Sendable, Equatable {
    public let name: String
    public let version: String
}

public actor MCPClient {
    private let transport: any MCPTransport
    private let protocolVersion: String
    private var nextID = 1
    public private(set) var serverInfo: MCPServerInfo?
    public private(set) var tools: [MCPTool] = []

    public init(transport: any MCPTransport, protocolVersion: String = "2025-11-25") {
        self.transport = transport
        self.protocolVersion = protocolVersion
    }

    @discardableResult
    public func connect(clientName: String = "ITermux", clientVersion: String = "0.1.0") async throws -> MCPServerInfo {
        let params: MCPJSONValue = .object([
            "protocolVersion": .string(protocolVersion),
            "capabilities": .object([:]),
            "clientInfo": .object([
                "name": .string(clientName),
                "version": .string(clientVersion)
            ])
        ])
        let result = try await request("initialize", params: params)
        guard let object = result.objectValue,
              let negotiatedVersion = object["protocolVersion"]?.stringValue,
              let server = object["serverInfo"]?.objectValue,
              let name = server["name"]?.stringValue,
              let serverVersion = server["version"]?.stringValue else {
            throw MCPTransportError.invalidResponse
        }
        guard negotiatedVersion == protocolVersion else {
            throw MCPTransportError.protocolVersionMismatch(expected: protocolVersion, actual: negotiatedVersion)
        }
        let info = MCPServerInfo(name: name, version: serverVersion)
        serverInfo = info
        await transport.markInitialized()
        try await transport.notify(method: "notifications/initialized", params: nil)
        return info
    }

    public func ping() async throws {
        _ = try await request("ping", params: .object([:]))
    }

    @discardableResult
    public func discoverTools() async throws -> [MCPTool] {
        var discovered: [MCPTool] = []
        var cursor: String?
        var seenCursors = Set<String>()
        repeat {
            var params: [String: MCPJSONValue] = [:]
            if let cursor {
                guard seenCursors.insert(cursor).inserted else { throw MCPTransportError.invalidResponse }
                params["cursor"] = .string(cursor)
            }
            let result = try await request("tools/list", params: .object(params))
            guard let object = result.objectValue,
                  case .array(let rawTools)? = object["tools"] else {
                throw MCPTransportError.invalidResponse
            }
            let data = try JSONEncoder().encode(MCPJSONValue.array(rawTools))
            discovered += try JSONDecoder().decode([MCPTool].self, from: data)
            cursor = object["nextCursor"]?.stringValue
        } while cursor != nil
        tools = discovered
        return discovered
    }

    public func callTool(name: String, arguments: [String: MCPJSONValue]) async throws -> MCPToolCallResult {
        let params: MCPJSONValue = .object([
            "name": .string(name),
            "arguments": .object(arguments)
        ])
        let result = try await request("tools/call", params: params)
        let data = try JSONEncoder().encode(result)
        return try JSONDecoder().decode(MCPToolCallResult.self, from: data)
    }

    public func close() async throws {
        try await transport.close()
        tools = []
        serverInfo = nil
    }

    private func request(_ method: String, params: MCPJSONValue?) async throws -> MCPJSONValue {
        let id = nextID
        nextID += 1
        return try await transport.send(method: method, params: params, id: id)
    }
}
