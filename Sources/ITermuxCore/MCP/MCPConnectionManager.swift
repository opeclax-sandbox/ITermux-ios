import Foundation

public struct MCPServerConfiguration: Sendable, Equatable, Identifiable {
    public let id: String
    public let endpoint: URL
    public let protocolVersion: String

    public init(id: String, endpoint: URL, protocolVersion: String = "2025-11-25") {
        self.id = id
        self.endpoint = endpoint
        self.protocolVersion = protocolVersion
    }
}

public actor MCPConnectionManager {
    private var clients: [String: MCPClient] = [:]

    public init() {}

    @discardableResult
    public func connect(
        to configuration: MCPServerConfiguration,
        headers: [String: String] = [:]
    ) async throws -> MCPServerInfo {
        guard configuration.endpoint.scheme?.lowercased() == "https" ||
              configuration.endpoint.host == "localhost" ||
              configuration.endpoint.host == "127.0.0.1" else {
            throw MCPTransportError.invalidResponse
        }
        let transport = MCPStreamableHTTPTransport(
            endpoint: configuration.endpoint,
            protocolVersion: configuration.protocolVersion,
            headers: headers
        )
        let client = MCPClient(transport: transport, protocolVersion: configuration.protocolVersion)
        let serverInfo = try await client.connect()
        clients[configuration.id] = client
        return serverInfo
    }

    public func register(_ client: MCPClient, for serverID: String) {
        clients[serverID] = client
    }

    public func client(for serverID: String) -> MCPClient? {
        clients[serverID]
    }

    public func disconnect(serverID: String) async {
        guard let client = clients.removeValue(forKey: serverID) else { return }
        try? await client.close()
    }

    public func disconnectAll() async {
        let activeClients = Array(clients.values)
        clients.removeAll()
        for client in activeClients { try? await client.close() }
    }

    public var connectedServerIDs: [String] {
        clients.keys.sorted()
    }
}
