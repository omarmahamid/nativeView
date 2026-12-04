import Foundation

enum HTTPFetch {
    static let userAgent = "nativeView/0.1"

    static func request(_ url: URL, headers: [String: String] = [:]) -> URLRequest {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        return request
    }

    static func data(for request: URLRequest, session: URLSession) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw FeedError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw FeedError.transport("no HTTP response") }
        switch http.statusCode {
        case 200..<300: return data
        case 401, 403: throw FeedError.rejected("HTTP \(http.statusCode)")
        default: throw FeedError.transport("HTTP \(http.statusCode)")
        }
    }
}
