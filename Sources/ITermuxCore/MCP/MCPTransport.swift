import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum MCPTransportError: Error, LocalizedError, Sendable {
    case invalidResponse
    case httpStatus(Int, String)
    case missingJSONRPCResponse
    case remoteError(code: Int, message: String)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The MCP server returned an invalid response."
        case .httpStatus(let code, let body): return "MCP HTTP error \(code): \(body)"
        case .missingJSONRPCResponse: return "The MCP server did not return a JSON-RPC response."
        case .remoteError(let code, let message): return "MCP error \(code): \(message)"
        }
    }
}

public protocol MCPTransport: Sendable {
    func send(method: String, params: MCPJSONValue?, id: Int) async throws -> MCPJSONValue
    func notify(method: String, params: MCPJSONValue?) async throws
}

public actor MCPStreamableHTTPTransport: MCPTransport {
    private let endpoint: URL
    private let session: URLSession
    private let additionalHeaders: [String: String]
    private let protocolVersion: String
    private var sessionID: String?

    public init(
        endpoint: URL,
        protocolVersion: String = "2025-11-25",
        headers: [String: String] = [:],
        session: URLSession = .shared
    ) {
        self.endpoint = endpoint
        self.protocolVersion = protocolVersion
        self.additionalHeaders = headers
        self.session = session
    }

    public func send(method: String, params: MCPJSONValue?, id: Int) async throws -> MCPJSONValue {
        var body: [String: MCPJSONValue] = [
            "jsonrpc": .string("2.0"),
            "id": .number(Double(id)),
            "method": .string(method)
        ]
        if let params { body["params"] = params }
        let data = try JSONEncoder().encode(MCPJSONValue.object(body))
        let responseData = try await post(data)
        guard let envelope = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
            throw MCPTransportError.missingJSONRPCResponse
        }
        if let error = envelope["error"] as? [String: Any] {
            throw MCPTransportError.remoteError(
                code: error["code"] as? Int ?? -1,
                message: error["message"] as? String ?? "Unknown server error"
            )
        }
        guard let result = envelope["result"] else { throw MCPTransportError.missingJSONRPCResponse }
        let resultData = try JSONSerialization.data(withJSONObject: result, options: [.fragmentsAllowed])
        return try JSONDecoder().decode(MCPJSONValue.self, from: resultData)
    }

    public func notify(method: String, params: MCPJSONValue?) async throws {
        var body: [String: MCPJSONValue] = [
            "jsonrpc": .string("2.0"),
            "method": .string(method)
        ]
        if let params { body["params"] = params }
        _ = try await post(JSONEncoder().encode(MCPJSONValue.object(body)))
    }

    private func post(_ data: Data) async throws -> Data {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.httpBody = data
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue(protocolVersion, forHTTPHeaderField: "MCP-Protocol-Version")
        if let sessionID { request.setValue(sessionID, forHTTPHeaderField: "MCP-Session-Id") }
        for (key, value) in additionalHeaders { request.setValue(value, forHTTPHeaderField: key) }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw MCPTransportError.invalidResponse }
        if let value = http.value(forHTTPHeaderField: "MCP-Session-Id") { sessionID = value }
        if let negotiated = http.value(forHTTPHeaderField: "MCP-Protocol-Version"), negotiated != protocolVersion {
            // The server-selected version is retained by the connection manager for diagnostics;
            // requests continue using the configured version until a reconnect is negotiated.
        }
        guard (200..<300).contains(http.statusCode) else {
            throw MCPTransportError.httpStatus(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        if let contentType = http.value(forHTTPHeaderField: "Content-Type"),
           contentType.lowercased().contains("text/event-stream") {
            let text = String(data: data, encoding: .utf8) ?? ""
            let payload = text.split(separator: "\n").compactMap { line -> String? in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.hasPrefix("data:") ? String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces) : nil
            }.last
            guard let payload, let eventData = payload.data(using: .utf8) else {
                throw MCPTransportError.missingJSONRPCResponse
            }
            return eventData
        }
        return data
    }
}
