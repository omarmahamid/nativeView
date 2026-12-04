import Foundation

extension FeedError {
    public var message: String {
        switch self {
        case .missingCredentials: "Missing credentials"
        case .rejected(let reason): "Rejected: \(reason)"
        case .transport(let reason): reason
        case .malformed(let reason): "Unexpected data: \(reason)"
        }
    }
}

extension Error {
    var feedMessage: String {
        (self as? FeedError)?.message ?? localizedDescription
    }
}
