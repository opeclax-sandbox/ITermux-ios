import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum MCPTransportError: Error, LocalizedError, Sendable {
    case invalidResponse
    case httpStatus(Int, String)
    case missingJSONRPCResponse
    case invalidResponseID(expected: Int, actual: Int?)
    case protocolVersionMismatch(expected: String, actual: String)
    case remoteError(code: Int, message: String)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The MCP server returned an invalid response."
        case .httpStatus(let code, let body): return "MCP HTTP error \(code): \(body)"
        case .missingJSONRPCResponse: return "The MCP server did not return a JSON-RPC response."
        case .invalidResponseID(let expected, let actual):
            return "MCP response ID mismatch (expected \(expected), received \(actual.map(String.init) ?? "none"))."
        case .protocolVersionMismatch(let expected, let actual):
            return "MCP protocol version mismatch (expected \(expected), received \(actual))."
        case .remoteError(let code, let message): return "MCP error \(code): \(message)"
        }
    }
}

public protocol MCPTransport: Sendable {
    func send(method: String, params: MCPJSONValue?, id: Int) async throws -> MCPJSONValue
    func notify(method: String, params: MCPJSONValue?) async throws
    func markInitialized() async
    func close() async throws
}

public extension MCPTransport {
    func markInitialized() async {}
    func close() async throws {}
}

public actor MCPStreamableHTTPTransport: MCPTransport {
    private let endpoint: URL
    private let session: URLSession
    private let additionalHeaders: [String: String]
    private let protocolVersion: String
    private var sessionID: String?
    private var isInitialized = false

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
        let requestData = try JSONEncoder().encode(MCPJSONValue.object(body))
        let responseData = try await post(requestData, expectedResponseID: id)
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
        let requestData = try JSONEncoder().encode(MCPJSONValue.object(body))
        _ = try await post(requestData, expectedResponseID: nil)
    }

    public func markInitialized() async {
        isInitialized = true
    }

    public func close() async throws {
        guard let sessionID else { return }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "DELETE"
        request.setValue(sessionID, forHTTPHeaderField: "MCP-Session-Id")
        if isInitialized {
            request.setValue(protocolVersion, forHTTPHeaderField: "MCP-Protocol-Version")
        }
        for (key, value) in additionalHeaders { request.setValue(value, forHTTPHeaderField: key) }
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw MCPTransportError.invalidResponse }
        // 404 means the server has already expired the session; 405 means
        // session termination is not supported by that server.
        guard (200..<300).contains(http.statusCode) || http.statusCode == 404 || http.statusCode == 405 else {
            throw MCPTransportError.httpStatus(http.statusCode, "Session termination failed")
        }
        self.sessionID = nil
    }

    private func post(_ data: Data, expectedResponseID: Int?) async throws -> Data {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.httpBody = data
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        if isInitialized {
            request.setValue(protocolVersion, forHTTPHeaderField: "MCP-Protocol-Version")
        }
        if let sessionID { request.setValue(sessionID, forHTTPHeaderField: "MCP-Session-Id") }
        for (key, value) in additionalHeaders { request.setValue(value, forHTTPHeaderField: key) }

        let (responseBody, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw MCPTransportError.invalidResponse }
        if let value = http.value(forHTTPHeaderField: "MCP-Session-Id") { sessionID = value }
        guard (200..<300).contains(http.statusCode) else {
            throw MCPTransportError.httpStatus(http.statusCode, String(data: responseBody, encoding: .utf8) ?? "")
        }

        guard let expectedResponseID else { return responseBody }
        let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
        if contentType.contains("text/event-stream") {
            return try Self.responseFromEventStream(responseBody, expectedID: expectedResponseID)
        }
        guard !responseBody.isEmpty else { throw MCPTransportError.missingJSONRPCResponse }
        try Self.validateResponseID(in: responseBody, expectedID: expectedResponseID)
        return responseBody
    }

    private static func responseFromEventStream(_ data: Data, expectedID: Int) throws -> Data {
        guard let text = String(data: data, encoding: .utf8) else {
            throw MCPTransportError.missingJSONRPCResponse
        }
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        for frame in normalized.components(separatedBy: "\n\n") {
            let dataLines = frame.split(separator: "\n").compactMap { line -> String? in
                let value = String(line)
                guard value.hasPrefix("data:") else { return nil }
                return String(value.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            }
            guard !dataLines.isEmpty,
                  let payload = dataLines.joined(separator: "\n").data(using: .utf8) else { continue }
            if (try? validateResponseID(in: payload, expectedID: expectedID)) != nil {
                return payload
            }
        }
        throw MCPTransportError.missingJSONRPCResponse
    }

    private static func validateResponseID(in data: Data, expectedID: Int) throws {
        guard let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw MCPTransportError.missingJSONRPCResponse
        }
        let actual = (envelope["id"] as? NSNumber)?.intValue
        guard actual == expectedID else {
            throw MCPTransportError.invalidResponseID(expected: expectedID, actual: actual)
        }
    }
}
