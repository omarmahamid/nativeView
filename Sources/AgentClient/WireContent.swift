import Foundation

public struct ResourceLink: Codable, Sendable, Hashable {
    public let name: String
    public let uri: String
    public let mimeType: String?
    public let description: String?

    public init(name: String, uri: String, mimeType: String? = nil, description: String? = nil) {
        self.name = name
        self.uri = uri
        self.mimeType = mimeType
        self.description = description
    }
}

public struct ResourceContents: Codable, Sendable, Hashable {
    public let uri: String
    public let text: String?
    public let blob: String?
    public let mimeType: String?

    public init(uri: String, text: String? = nil, blob: String? = nil, mimeType: String? = nil) {
        self.uri = uri
        self.text = text
        self.blob = blob
        self.mimeType = mimeType
    }
}

public enum ContentBlock: Sendable, Hashable {
    case text(String)
    case resourceLink(ResourceLink)
    case resource(ResourceContents)
    case image(mimeType: String?)
    case audio(mimeType: String?)
    case unknown(String)

    public var displayText: String {
        switch self {
        case .text(let text): text
        case .resourceLink(let link): link.name
        case .resource(let resource): resource.text ?? resource.uri
        case .image: "[image]"
        case .audio: "[audio]"
        case .unknown(let kind): "[\(kind)]"
        }
    }
}

extension ContentBlock: Codable {
    private enum Key: String, CodingKey {
        case type, text, resource, mimeType
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "text": self = .text(try container.decode(String.self, forKey: .text))
        case "resource_link": self = .resourceLink(try ResourceLink(from: decoder))
        case "resource": self = .resource(try container.decode(ResourceContents.self, forKey: .resource))
        case "image": self = .image(mimeType: try? container.decodeIfPresent(String.self, forKey: .mimeType))
        case "audio": self = .audio(mimeType: try? container.decodeIfPresent(String.self, forKey: .mimeType))
        default: self = .unknown(type)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Key.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .resourceLink(let link):
            try container.encode("resource_link", forKey: .type)
            try link.encode(to: encoder)
        case .resource(let resource):
            try container.encode("resource", forKey: .type)
            try container.encode(resource, forKey: .resource)
        case .image(let mimeType):
            try container.encode("image", forKey: .type)
            try container.encodeIfPresent(mimeType, forKey: .mimeType)
        case .audio(let mimeType):
            try container.encode("audio", forKey: .type)
            try container.encodeIfPresent(mimeType, forKey: .mimeType)
        case .unknown(let kind):
            try container.encode(kind, forKey: .type)
        }
    }
}
