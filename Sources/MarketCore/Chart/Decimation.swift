import Foundation

public struct BarGroup: Equatable, Sendable {
    public let range: Range<Int>

    public init(range: Range<Int>) {
        self.range = range
    }

    public var x: Double { Double(range.lowerBound + range.upperBound - 1) / 2 }
    public var width: Double { Double(range.count) }

    public func aggregate(_ bars: [Bar]) -> Bar {
        let slice = bars[range]
        let volume = slice.reduce(0) { $0 + $1.volume } / Double(range.count)
        return Bar(
            time: slice[range.lowerBound].time,
            open: slice[range.lowerBound].open,
            high: slice.map(\.high).max() ?? 0,
            low: slice.map(\.low).min() ?? 0,
            close: slice[range.upperBound - 1].close,
            volume: volume
        )
    }
}

public enum Decimation {
    public static let maxMarks = 300

    public static func groups(window: Range<Int>, maxMarks: Int = Decimation.maxMarks) -> [BarGroup] {
        guard !window.isEmpty, maxMarks > 0 else { return [] }
        let size = max(1, Int((Double(window.count) / Double(maxMarks)).rounded(.up)))
        return stride(from: window.lowerBound, to: window.upperBound, by: size).map {
            BarGroup(range: $0..<min($0 + size, window.upperBound))
        }
    }
}
