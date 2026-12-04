import Foundation

public struct AlpacaCredentials: Codable, Sendable, Equatable {
    public let keyID: String
    public let secret: String

    public init(keyID: String, secret: String) {
        self.keyID = keyID
        self.secret = secret
    }
}

public typealias AlpacaCredentialProvider = @Sendable () -> AlpacaCredentials?
