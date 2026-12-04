import Foundation

public struct TimeTick: Equatable, Sendable {
    public enum Emphasis: Sendable { case regular, boundary, year }

    public let index: Int
    public let label: String
    public let emphasis: Emphasis
}

public struct TimeAxisLayout: Equatable, Sendable {
    public let ticks: [TimeTick]
    public let separators: [Int]
}

public enum TimeAxis {
    public static let labelSpacing = 74.0
    public static let hiddenPadding = 3.3

    private static let timeSteps = [5, 10, 15, 30, 60, 120, 180, 240, 360, 720]
    private static let dailyRegularLimit = 90

    private struct Candidate {
        let index: Int
        let label: String
        let emphasis: TimeTick.Emphasis
        let priority: Int
    }

    public static func layout(
        bars: [Bar],
        range: Range<Int>,
        interval: BarInterval,
        timeZone: TimeZone,
        width: Double,
        labelSpacing: Double = TimeAxis.labelSpacing
    ) -> TimeAxisLayout {
        guard !range.isEmpty, range.lowerBound >= 0, range.upperBound <= bars.count, width > 0 else {
            return TimeAxisLayout(ticks: [], separators: [])
        }
        let clock = ChartClock(timeZone: timeZone, interval: interval)
        let from = max(range.lowerBound - 1, 0)
        let parts = bars[from..<range.upperBound].map { clock.parts($0.time) }
        func part(_ index: Int) -> ChartClock.Parts { parts[index - from] }

        let pixelsPerBar = width / (Double(range.count) + hiddenPadding)
        let gap = max(1, Int((labelSpacing / pixelsPerBar).rounded(.up)))
        let daily = interval == .d1

        var candidates: [Candidate] = []
        var separators: [Int] = []
        for index in range where index > from {
            let current = part(index)
            let previous = part(index - 1)
            if daily {
                if current.year != previous.year {
                    candidates.append(Candidate(index: index, label: String(current.year), emphasis: .year, priority: 3))
                    separators.append(index)
                } else if current.month != previous.month {
                    candidates.append(Candidate(index: index, label: ChartClock.monthName(current.month), emphasis: .boundary, priority: 2))
                }
            } else if current.dayKey != previous.dayKey {
                candidates.append(Candidate(index: index, label: ChartClock.dayLabel(current), emphasis: .boundary, priority: 2))
                if index > range.lowerBound { separators.append(index) }
            }
        }
        candidates += regular(range: range, gap: gap, interval: interval, parts: part)

        let edgeGap = max(1, Int(Double(gap) * 0.75))
        var accepted: [Candidate] = []
        for candidate in candidates.sorted(by: { ($0.priority, -$0.index) > ($1.priority, -$1.index) })
        where accepted.allSatisfy({ abs($0.index - candidate.index) >= gap }) {
            accepted.append(candidate)
        }
        if accepted.allSatisfy({ $0.index - range.lowerBound >= edgeGap }) {
            accepted.append(edge(range.lowerBound, daily: daily, part: part(range.lowerBound)))
        }
        let ticks = accepted.sorted { $0.index < $1.index }.map { TimeTick(index: $0.index, label: $0.label, emphasis: $0.emphasis) }
        return TimeAxisLayout(ticks: ticks, separators: separators)
    }

    private static func regular(
        range: Range<Int>, gap: Int, interval: BarInterval, parts part: (Int) -> ChartClock.Parts
    ) -> [Candidate] {
        if interval == .d1 {
            guard range.count <= dailyRegularLimit else { return [] }
            return stride(from: range.lowerBound, to: range.upperBound, by: gap).map {
                Candidate(index: $0, label: ChartClock.dayLabel(part($0)), emphasis: .regular, priority: 1)
            }
        }
        let spanMinutes = Double(gap) * interval.seconds / 60
        guard spanMinutes < 1440 else { return [] }
        let step = timeSteps.first { Double($0) >= spanMinutes } ?? timeSteps[timeSteps.count - 1]
        return range.compactMap { index in
            let current = part(index)
            guard current.minuteOfDay % step == 0 else { return nil }
            return Candidate(index: index, label: ChartClock.clock(current), emphasis: .regular, priority: 1)
        }
    }

    private static func edge(_ index: Int, daily: Bool, part: ChartClock.Parts) -> Candidate {
        Candidate(index: index, label: daily ? ChartClock.dayLabel(part) : ChartClock.clock(part), emphasis: .regular, priority: 0)
    }
}
