import Foundation

public enum ChartStyle: String, Codable, Sendable, CaseIterable, Hashable {
    case candles, line
}

public struct ChartHover: Equatable, Sendable {
    public let index: Int
    public let pane: IndicatorPane
    public let yFraction: Double

    public init(index: Int, pane: IndicatorPane, yFraction: Double) {
        self.index = index
        self.pane = pane
        self.yFraction = min(max(yFraction, 0), 1)
    }
}

public struct ChartViewport: Equatable, Sendable {
    public static let minimumCount = 20
    public static let defaultCount = 120
    public static let edgeThreshold = 8

    public private(set) var first: Int
    public private(set) var count: Int
    public private(set) var total: Int
    public private(set) var hover: ChartHover?
    public var style: ChartStyle
    public var indicators: Set<Indicator>

    public init(style: ChartStyle = .candles, indicators: Set<Indicator> = Indicator.defaults) {
        first = 0
        count = 0
        total = 0
        hover = nil
        self.style = style
        self.indicators = indicators
    }

    public var range: Range<Int> { first..<(first + count) }
    public var isFollowingLatest: Bool { first + count >= total }
    public var isNearLeftEdge: Bool { total > 0 && first <= Self.edgeThreshold }
    public var xDomain: ClosedRange<Double> { (Double(first) - 0.8)...(Double(first + count) + 2.5) }

    public func panned(bars delta: Double) -> ChartViewport {
        var next = self
        next.first = first + Int(delta.rounded())
        return next.normalized()
    }

    public func zoomed(by factor: Double, anchor: Double) -> ChartViewport {
        guard factor.isFinite, factor > 0, count > 0 else { return self }
        let fraction = min(max(anchor, 0), 1)
        let pinned = Double(first) + fraction * Double(count)
        var next = self
        next.count = Int((Double(count) / factor).rounded())
        next.count = next.clampedCount(next.count)
        next.first = Int((pinned - fraction * Double(next.count)).rounded())
        return next.normalized()
    }

    public func followingLatest() -> ChartViewport {
        var next = self
        next.first = total - count
        return next.normalized()
    }

    public func hovering(_ hover: ChartHover?) -> ChartViewport {
        var next = self
        next.hover = count == 0 ? nil : hover
        return next.normalized()
    }

    public func prepending(_ added: Int) -> ChartViewport {
        resized(total: total + max(added, 0), shift: max(added, 0))
    }

    public func resized(total newTotal: Int, shift: Int = 0) -> ChartViewport {
        var next = self
        let wasFollowing = isFollowingLatest
        next.total = max(newTotal, 0)
        if total == 0 {
            next.count = min(Self.defaultCount, next.total)
            next.first = next.total - next.count
        } else if wasFollowing {
            next.first = next.total - count
        } else {
            next.first = first + shift
        }
        next.hover = hover.map { ChartHover(index: $0.index + shift, pane: $0.pane, yFraction: $0.yFraction) }
        return next.normalized()
    }

    public func zoomedToAll() -> ChartViewport {
        var next = self
        next.count = total
        return next.normalized()
    }

    private func clampedCount(_ value: Int) -> Int {
        min(max(value, min(Self.minimumCount, total)), total)
    }

    private func normalized() -> ChartViewport {
        var next = self
        next.count = clampedCount(count)
        next.first = min(max(first, 0), total - next.count)
        if let hover = next.hover {
            let index = min(max(hover.index, next.first), next.first + next.count - 1)
            next.hover = next.count == 0 ? nil : ChartHover(index: index, pane: hover.pane, yFraction: hover.yFraction)
        }
        return next
    }
}

public struct ChartPreferences: Codable, Equatable, Sendable {
    public var style: ChartStyle
    public var indicators: [Indicator]

    public init(style: ChartStyle, indicators: Set<Indicator>) {
        self.style = style
        self.indicators = Indicator.allCases.filter(indicators.contains)
    }

    public static let standard = ChartPreferences(style: .candles, indicators: Indicator.defaults)

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        style = (try? container.decode(ChartStyle.self, forKey: .style)) ?? .candles
        let names = (try? container.decode([String].self, forKey: .indicators)) ?? Indicator.defaults.map(\.rawValue)
        indicators = names.compactMap(Indicator.init(rawValue:))
    }

    public func applying(to viewport: ChartViewport) -> ChartViewport {
        var next = viewport
        next.style = style
        next.indicators = Set(indicators)
        return next
    }

    private enum CodingKeys: String, CodingKey { case style, indicators }
}
