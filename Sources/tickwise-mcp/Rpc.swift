import Foundation
import MarketTools

enum Rpc {
    enum Code: Int {
        case parseError = -32700
        case invalidRequest = -32600
        case methodNotFound = -32601
        case invalidParams = -32602
    }

    static func success(id: ToolJSON, _ result: ToolJSON) -> ToolJSON {
        ["jsonrpc": "2.0", "id": id, "result": result]
    }

    static func failure(id: ToolJSON, _ code: Code, _ message: String) -> ToolJSON {
        ["jsonrpc": "2.0", "id": id, "error": ["code": .number(Double(code.rawValue)), "message": .string(message)]]
    }
}
