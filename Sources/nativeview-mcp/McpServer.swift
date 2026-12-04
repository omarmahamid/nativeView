import Foundation
import MarketTools

struct McpServer: Sendable {
    let client: ToolSocketClient

    static let supportedVersions = ["2025-06-18", "2025-03-26", "2024-11-05"]
    static let instructions = "nativeview exposes live market data from the running nativeView macOS app: quotes, candles and indicators for any Coinbase or US equity symbol, the chart on screen, and price alerts. Data comes from the app's own feeds, so nativeView must be open. Read tools are safe to call freely. show_chart, create_alert and delete_alert change the app, so use them only when the user asks."

    func reply(toLine line: Data) async -> ToolJSON? {
        guard let message = try? ToolJSON(parsing: line) else { return Rpc.failure(id: .null, .parseError, "Parse error") }
        guard message.objectValue != nil else { return Rpc.failure(id: .null, .invalidRequest, "Invalid request") }
        guard let method = message["method"]?.stringValue else { return nil }
        guard let id = message["id"] else { return nil }
        let params = message["params"] ?? .null
        switch method {
        case "initialize": return Rpc.success(id: id, initialize(params))
        case "ping": return Rpc.success(id: id, [:])
        case "tools/list": return Rpc.success(id: id, toolList())
        case "tools/call": return await call(id: id, params: params)
        default: return Rpc.failure(id: id, .methodNotFound, "Method not found: \(method)")
        }
    }

    private func initialize(_ params: ToolJSON) -> ToolJSON {
        let requested = params["protocolVersion"]?.stringValue
        let version = requested.flatMap { Self.supportedVersions.contains($0) ? $0 : nil } ?? Self.supportedVersions[0]
        return [
            "protocolVersion": .string(version),
            "capabilities": ["tools": [:]],
            "serverInfo": ["name": "nativeview", "version": "0.1.0"],
            "instructions": .string(Self.instructions),
        ]
    }

    private func toolList() -> ToolJSON {
        let tools = ToolRegistry.all.map { spec -> ToolJSON in
            [
                "name": .string(spec.name.rawValue),
                "description": .string(spec.description),
                "inputSchema": spec.inputSchema,
                "annotations": ["readOnlyHint": .bool(spec.readOnly)],
            ]
        }
        return ["tools": .array(tools)]
    }

    private func call(id: ToolJSON, params: ToolJSON) async -> ToolJSON {
        guard let name = params["name"]?.stringValue else { return Rpc.failure(id: id, .invalidParams, "tools/call needs a tool name") }
        guard let tool = ToolName(rawValue: name) else {
            let known = ToolName.allCases.map(\.rawValue).joined(separator: ", ")
            return Rpc.success(id: id, Self.result(.error("Unknown tool '\(name)'. Available tools: \(known).")))
        }
        let response = await client.call(ToolRequest(tool: tool.rawValue, arguments: params["arguments"] ?? .null))
        return Rpc.success(id: id, Self.result(response))
    }

    private static func result(_ response: ToolResponse) -> ToolJSON {
        ["content": [["type": "text", "text": .string(response.text)]], "isError": .bool(response.isError)]
    }
}
