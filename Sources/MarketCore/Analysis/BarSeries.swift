import Foundation

public enum BarSeries {
    public static func folding(_ quote: Quote, into bars: [Bar], interval: BarInterval) -> [Bar] {
        let bucket = interval.bucketStart(for: quote.time)
        guard let last = bars.last else {
            return [opening(at: bucket, price: quote.price)]
        }
        if bucket < last.time { return bars }
        var updated = bars
        if bucket == last.time {
            updated[updated.count - 1] = Bar(
                time: last.time,
                open: last.open,
                high: max(last.high, quote.price),
                low: min(last.low, quote.price),
                close: quote.price,
                volume: last.volume
            )
        } else {
            updated.append(opening(at: bucket, price: quote.price))
        }
        return updated
    }

    private static func opening(at time: Date, price: Double) -> Bar {
        Bar(time: time, open: price, high: price, low: price, close: price, volume: 0)
    }
}
