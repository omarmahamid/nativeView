import Foundation

public struct PromptAttachment: Sendable, Hashable {
    public let name: String
    public let summary: String
    public let fileURL: URL

    public init(name: String, summary: String, fileURL: URL) {
        self.name = name
        self.summary = summary
        self.fileURL = fileURL
    }
}

public enum AgentPrompt {
    public static let analysis = "Analyze this chart. Describe the trend and momentum, the key support and resistance levels, what the EMA 20, EMA 50, VWAP and RSI are saying, and anything unusual in the recent bars. Be concrete and cite prices. Do not give investment advice."

    public static func blocks(for submission: ComposerState.Submission, attachment: PromptAttachment?, embeddedContext: Bool) -> [ContentBlock] {
        blocks(text: submission.text, attachment: submission.attachChart ? attachment : nil, embeddedContext: embeddedContext)
    }

    public static func blocks(text: String, attachment: PromptAttachment?, embeddedContext: Bool) -> [ContentBlock] {
        var blocks: [ContentBlock] = [.text(text)]
        guard let attachment else { return blocks }
        if embeddedContext {
            blocks.append(.resource(ResourceContents(uri: "nativeview://chart-summary/\(attachment.name)", text: attachment.summary, mimeType: "text/plain")))
        } else {
            blocks.append(.text(attachment.summary))
        }
        blocks.append(.resourceLink(ResourceLink(name: attachment.name, uri: attachment.fileURL.absoluteString, mimeType: "text/csv")))
        return blocks
    }
}
