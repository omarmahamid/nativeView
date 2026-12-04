import Foundation

public protocol RouterSink: Sendable {
    func receive(_ quote: Quote) async
    func receive(status: FeedStatus, for venue: Venue) async
}
