import Darwin
import Foundation
import MarketTools

enum ToolSocketChecks {
    static func request(_ tool: String, _ arguments: ToolJSON = .null) -> ToolRequest {
        ToolRequest(tool: tool, arguments: arguments)
    }

    static func mode(of path: String) -> mode_t? {
        var info = stat()
        return lstat(path, &info) == 0 ? info.st_mode & 0o777 : nil
    }

    static func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    static func leaveStaleSocket(at path: String) throws {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        try expect(descriptor >= 0, "socket")
        defer { close(descriptor) }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            for (index, byte) in path.utf8CString.enumerated() { buffer[index] = UInt8(bitPattern: byte) }
        }
        let bound = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        try expectEqual(bound, 0)
    }

    static let all: [Check] = [
        Check(name: "Socket server and client round trip, file mode 0600, removed on stop") {
            let path = shortSocketPath()
            let server = ToolSocketServer(path: path, host: SyntheticHost())
            try server.start()
            try expectEqual(mode(of: path), 0o600)
            let client = ToolSocketClient(path: path)
            let state = await client.call(request("get_chart_state"))
            try expect(!state.isError && state.text.contains("symbol: COINBASE:BTC-USD"), "\(state)")
            let invalid = await client.call(request("get_quote", ["symbol": "nope"]))
            try expect(invalid.isError && invalid.text.contains("Invalid symbol"), "\(invalid)")
            let unknown = await client.call(request("frobnicate"))
            try expect(unknown.isError && unknown.text.contains("Unknown tool"), "\(unknown)")
            server.stop()
            try expect(!exists(path), "socket file removed on stop")
            let after = await client.call(request("get_chart_state"))
            try expectEqual(after, .error(ToolSocketClient.notRunningText))
            try server.start()
            let again = await client.call(request("get_chart_state"))
            try expect(!again.isError, "restart serves again: \(again)")
            server.stop()
            server.stop()
            try expect(!exists(path), "no socket after the second stop")
        },
        Check(name: "Socket server answers concurrent requests in parallel without mixing responses") {
            let path = shortSocketPath()
            let server = ToolSocketServer(path: path, host: SyntheticHost())
            try server.start()
            defer { server.stop() }
            let client = ToolSocketClient(path: path)
            let started = Date()
            let texts = await withTaskGroup(of: (Int, ToolResponse).self) { group in
                for limit in 1...40 {
                    group.addTask { (limit, await client.call(request("get_bars", ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": .number(Double(limit))]))) }
                }
                var collected: [(Int, ToolResponse)] = []
                for await item in group { collected.append(item) }
                return collected
            }
            try expectEqual(texts.count, 40)
            for (limit, response) in texts {
                try expect(!response.isError && response.text.contains("bars: \(limit) order"), "limit \(limit): \(response.text.prefix(80))")
                try expectEqual(response.text.split(separator: "\n").count, limit + 2)
            }
            let slow = await withTaskGroup(of: ToolResponse.self) { group in
                for _ in 0..<10 {
                    group.addTask { await client.call(request("get_bars", ["symbol": "COINBASE:SLOW-USD", "interval": "5m", "limit": 1])) }
                }
                var results: [ToolResponse] = []
                for await item in group { results.append(item) }
                return results
            }
            try expect(slow.allSatisfy { !$0.isError }, "slow calls succeed")
            let elapsed = Date().timeIntervalSince(started)
            try expect(elapsed < 3, "ten 0.4s calls ran in parallel, took \(elapsed)s")
        },
        Check(name: "Socket client reports not running for a missing or stale socket and a timeout for a stuck host") {
            let missing = shortSocketPath()
            let gone = await ToolSocketClient(path: missing).call(request("get_watchlist"))
            try expectEqual(gone, .error("nativeView is not running. Open the app and try again."))
            let stale = shortSocketPath()
            try leaveStaleSocket(at: stale)
            defer { try? FileManager.default.removeItem(atPath: stale) }
            let refused = await ToolSocketClient(path: stale).call(request("get_watchlist"))
            try expectEqual(refused, .error(ToolSocketClient.notRunningText))
            let path = shortSocketPath()
            let server = ToolSocketServer(path: path, host: SyntheticHost())
            try server.start()
            defer { server.stop() }
            let slow = await ToolSocketClient(path: path, timeout: 1).call(request("get_bars", ["symbol": "COINBASE:HANG-USD", "interval": "5m"]))
            try expect(slow.isError && slow.text.contains("did not answer within 1 seconds"), "\(slow)")
        },
        Check(name: "Socket server replaces a stale socket file and refuses live or foreign paths") {
            let stale = shortSocketPath()
            try leaveStaleSocket(at: stale)
            let server = ToolSocketServer(path: stale, host: SyntheticHost())
            try server.start()
            let served = await ToolSocketClient(path: stale).call(request("get_chart_state"))
            try expect(!served.isError, "stale file replaced: \(served)")
            let rival = ToolSocketServer(path: stale, host: SyntheticHost())
            do {
                try rival.start()
                throw CheckFailure(description: "a second server on a live socket must fail")
            } catch let error as CheckFailure {
                throw error
            } catch {
                try expect("\(error)".contains("already serving"), "\(error)")
            }
            let stillServed = await ToolSocketClient(path: stale).call(request("get_chart_state"))
            try expect(!stillServed.isError, "first server unaffected: \(stillServed)")
            server.stop()
            let folder = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: folder) }
            let plain = folder.appendingPathComponent("plain").path
            try Data("keep me".utf8).write(to: URL(fileURLWithPath: plain))
            do {
                try ToolSocketServer(path: plain, host: SyntheticHost()).start()
                throw CheckFailure(description: "a regular file must not be replaced")
            } catch let error as CheckFailure {
                throw error
            } catch {
                try expect("\(error)".contains("not a socket"), "\(error)")
            }
            try expectEqual(try String(contentsOfFile: plain, encoding: .utf8), "keep me")
            let tooLong = folder.path + "/" + String(repeating: "x", count: 120) + ".sock"
            do {
                try ToolSocketServer(path: tooLong, host: SyntheticHost()).start()
                throw CheckFailure(description: "an over-long path must fail")
            } catch let error as CheckFailure {
                throw error
            } catch {
                try expect("\(error)".contains("too long"), "\(error)")
            }
        },
        Check(name: "Socket path honours NATIVEVIEW_SOCKET and defaults under Application Support") {
            try expectEqual(ToolSocketPath.resolved(environment: ["NATIVEVIEW_SOCKET": "/tmp/custom.sock"]), "/tmp/custom.sock")
            for environment in [[:], ["NATIVEVIEW_SOCKET": ""]] {
                let resolved = ToolSocketPath.resolved(environment: environment)
                try expect(resolved.hasSuffix("/nativeView/tools.sock"), resolved)
                try expectEqual(resolved, ToolSocketPath.standard)
            }
        },
    ]
}
