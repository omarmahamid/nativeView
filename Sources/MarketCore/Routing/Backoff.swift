import Foundation

public struct Backoff: Sendable, Equatable {
    public let base: TimeInterval
    public let cap: TimeInterval

    public init(base: TimeInterval = 1, cap: TimeInterval = 30) {
        self.base = base
        self.cap = cap
    }

    public func delay(afterFailures failures: Int) -> TimeInterval {
        let exponent = min(max(failures - 1, 0), 30)
        return min(cap, base * pow(2, Double(exponent)))
    }
}
