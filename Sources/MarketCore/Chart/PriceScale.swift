import Foundation

public struct VisibleExtremes: Equatable, Sendable {
    public let highIndex: Int
    public let highPrice: Double
    public let lowIndex: Int
    public let lowPrice: Double
}

public enum PriceScale {
    public static func domain(series: ChartSeries, window: Range<Int>, style: ChartStyle, indicators: Set<Indicator>) -> ClosedRange<Double> {
        guard let extremes = extremes(series: series, window: window, style: style) else { return 0...1 }
        var low = extremes.lowPrice
        var high = extremes.highPrice
        for indicator in indicators where indicator.spec.pane == .price {
            for column in indicator.spec.columns {
                let values = series.values(column)
                guard window.upperBound <= values.count else { continue }
                for value in values[window].compactMap({ $0 }) {
                    low = min(low, value)
                    high = max(high, value)
                }
            }
        }
        let pad = max((high - low) * 0.06, abs(high) * 1e-5, 1e-9)
        return (low - pad)...(high + pad)
    }

    public static func paneDomain(series: ChartSeries, window: Range<Int>, columns: [IndicatorColumn], includingZero: Bool) -> ClosedRange<Double> {
        var low = includingZero ? 0.0 : Double.infinity
        var high = includingZero ? 0.0 : -Double.infinity
        for column in columns {
            let values = series.values(column)
            guard window.upperBound <= values.count else { continue }
            for value in values[window].compactMap({ $0 }) {
                low = min(low, value)
                high = max(high, value)
            }
        }
        guard low.isFinite, high.isFinite else { return 0...1 }
        let pad = max((high - low) * 0.12, 1e-9)
        return (low - pad)...(high + pad)
    }

    public static func extremes(series: ChartSeries, window: Range<Int>, style: ChartStyle) -> VisibleExtremes? {
        guard !window.isEmpty, window.lowerBound >= 0, window.upperBound <= series.bars.count else { return nil }
        let highs = style == .candles ? series.bars.map(\.high) : series.bars.map(\.close)
        let lows = style == .candles ? series.bars.map(\.low) : series.bars.map(\.close)
        var high = window.lowerBound
        var low = window.lowerBound
        for index in window {
            if highs[index] > highs[high] { high = index }
            if lows[index] < lows[low] { low = index }
        }
        return VisibleExtremes(highIndex: high, highPrice: highs[high], lowIndex: low, lowPrice: lows[low])
    }
}

public struct PriceTicks: Equatable, Sendable {
    public let values: [Double]
    public let step: Double
}

extension PriceScale {
    public static func ticks(_ domain: ClosedRange<Double>, target: Int = 6) -> PriceTicks {
        let span = domain.upperBound - domain.lowerBound
        guard span > 0, span.isFinite, target > 0 else { return PriceTicks(values: [], step: 1) }
        let rough = span / Double(target)
        let magnitude = pow(10, floor(log10(rough)))
        let residual = rough / magnitude
        let factor = residual <= 1 ? 1.0 : residual <= 2 ? 2.0 : residual <= 2.5 ? 2.5 : residual <= 5 ? 5.0 : 10.0
        let step = factor * magnitude
        let first = (domain.lowerBound / step).rounded(.up)
        let last = (domain.upperBound / step).rounded(.down)
        guard first <= last, last - first < 200 else { return PriceTicks(values: [], step: step) }
        return PriceTicks(values: (Int(first)...Int(last)).map { Double($0) * step }, step: step)
    }
}

public struct PlotMapping: Equatable, Sendable {
    public let xDomain: ClosedRange<Double>
    public let yDomain: ClosedRange<Double>
    public let width: Double
    public let height: Double

    public init(xDomain: ClosedRange<Double>, yDomain: ClosedRange<Double>, width: Double, height: Double) {
        self.xDomain = xDomain
        self.yDomain = yDomain
        self.width = width
        self.height = height
    }

    public var pixelsPerBar: Double { width / (xDomain.upperBound - xDomain.lowerBound) }

    public func x(of index: Double) -> Double {
        (index - xDomain.lowerBound) / (xDomain.upperBound - xDomain.lowerBound) * width
    }

    public func index(atX x: Double) -> Double {
        xDomain.lowerBound + x / width * (xDomain.upperBound - xDomain.lowerBound)
    }

    public func y(of price: Double) -> Double {
        (yDomain.upperBound - price) / (yDomain.upperBound - yDomain.lowerBound) * height
    }

    public func price(atY y: Double) -> Double {
        yDomain.upperBound - y / height * (yDomain.upperBound - yDomain.lowerBound)
    }

    public func price(atFraction fraction: Double) -> Double {
        yDomain.upperBound - fraction * (yDomain.upperBound - yDomain.lowerBound)
    }
}
