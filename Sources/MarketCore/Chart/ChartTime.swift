import Foundation

public struct ChartClock: Sendable {
    public struct Parts: Equatable, Sendable {
        public let year: Int
        public let month: Int
        public let day: Int
        public let hour: Int
        public let minute: Int

        public var minuteOfDay: Int { hour * 60 + minute }
        public var dayKey: Int { year * 10_000 + month * 100 + day }
        public var monthKey: Int { year * 100 + month }
    }

    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    private let calendar: Calendar

    public init(timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    public init(timeZone: TimeZone, interval: BarInterval) {
        self.init(timeZone: interval == .d1 ? TimeZone(secondsFromGMT: 0) ?? timeZone : timeZone)
    }

    public func parts(_ date: Date) -> Parts {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return Parts(
            year: components.year ?? 1970,
            month: components.month ?? 1,
            day: components.day ?? 1,
            hour: components.hour ?? 0,
            minute: components.minute ?? 0
        )
    }

    public static func monthName(_ month: Int) -> String {
        months.indices.contains(month - 1) ? months[month - 1] : ""
    }

    public static func clock(_ parts: Parts) -> String {
        String(format: "%02d:%02d", parts.hour, parts.minute)
    }

    public static func dayLabel(_ parts: Parts) -> String {
        "\(parts.day) \(monthName(parts.month))"
    }

    public func axisDay(_ date: Date) -> String { Self.dayLabel(parts(date)) }

    public func full(_ date: Date, interval: BarInterval) -> String {
        let parts = parts(date)
        switch interval {
        case .d1: return "\(Self.dayLabel(parts)) \(parts.year)"
        default: return "\(Self.dayLabel(parts)) \(Self.clock(parts))"
        }
    }

    public static func label(_ date: Date, interval: BarInterval, timeZone: TimeZone) -> String {
        ChartClock(timeZone: timeZone, interval: interval).full(date, interval: interval)
    }
}
