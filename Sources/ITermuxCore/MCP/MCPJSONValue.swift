import Foundation

public enum MCPJSONValue: Codable, Sendable, Equatable {
    case object([String: MCPJSONValue])
    case array([MCPJSONValue])
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([String: MCPJSONValue].self) { self = .object(value) }
        else if let value = try? container.decode([MCPJSONValue].self) { self = .array(value) }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value") }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    public var objectValue: [String: MCPJSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    public var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }
}

public struct MCPTool: Codable, Sendable, Equatable, Identifiable {
    public var id: String { name }
    public let name: String
    public let description: String?
    public let inputSchema: MCPJSONValue

    enum CodingKeys: String, CodingKey {
        case name, description
        case inputSchema = "inputSchema"
    }
}

public struct MCPToolCallResult: Codable, Sendable, Equatable {
    public let content: [MCPJSONValue]?
    public let isError: Bool?
    public let structuredContent: MCPJSONValue?

    enum CodingKeys: String, CodingKey {
        case content
        case isError
        case structuredContent
    }
}
