import Foundation
import MarketCore

enum ChartStateChecks {
    static func loaded(_ total: Int) -> ChartViewport { ChartViewport().resized(total: total) }

    static let all: [Check] = [
        Check(name: "Viewport starts at the newest 120 bars and follows the latest") {
            let viewport = loaded(300)
            try expectEqual(viewport.count, 120)
            try expectEqual(viewport.first, 180)
            try expect(viewport.isFollowingLatest, "following at start")
            let small = loaded(50)
            try expectEqual(small.count, 50)
            try expectEqual(small.first, 0)
            try expectEqual(loaded(0).count, 0)
        },
        Check(name: "Pan moves the window and clamps at both ends") {
            let viewport = loaded(300)
            let left = viewport.panned(bars: -50)
            try expectEqual(left.first, 130)
            try expectEqual(left.count, 120)
            try expect(!left.isFollowingLatest, "panned left leaves the latest")
            try expectEqual(viewport.panned(bars: -10_000).first, 0)
            try expectEqual(left.panned(bars: 10_000).first, 180)
            try expect(left.panned(bars: 10_000).isFollowingLatest, "panning to the end follows again")
            try expectEqual(viewport.panned(bars: 12.6).first, 180)
            try expectEqual(loaded(50).panned(bars: -5).first, 0)
        },
        Check(name: "Zoom keeps the anchored bar under the pointer and respects 20 bars and all bars") {
            let viewport = loaded(300)
            let centre = viewport.zoomed(by: 2, anchor: 0.5)
            try expectEqual(centre.count, 60)
            try expectEqual(Double(centre.first) + 0.5 * Double(centre.count), Double(viewport.first) + 0.5 * Double(viewport.count))
            let leftAnchored = viewport.zoomed(by: 2, anchor: 0)
            try expectEqual(leftAnchored.first, viewport.first)
            let rightAnchored = viewport.zoomed(by: 2, anchor: 1)
            try expectEqual(rightAnchored.first + rightAnchored.count, viewport.first + viewport.count)
            try expectEqual(viewport.zoomed(by: 1000, anchor: 0.3).count, 20)
            let out = viewport.zoomed(by: 0.001, anchor: 0.3)
            try expectEqual(out.count, 300)
            try expectEqual(out.first, 0)
            try expectEqual(loaded(10).zoomed(by: 5, anchor: 0.5).count, 10)
            try expectEqual(viewport.zoomed(by: .nan, anchor: 0.5), viewport)
            try expectEqual(viewport.zoomed(by: -2, anchor: 0.5), viewport)
        },
        Check(name: "Zoom out at the left edge of a panned window stays inside the loaded bars") {
            let viewport = loaded(300).panned(bars: -1000).zoomed(by: 0.5, anchor: 0.9)
            try expectEqual(viewport.count, 240)
            try expectEqual(viewport.first, 0)
            try expect(viewport.range.upperBound <= 300, "window inside loaded bars")
        },
        Check(name: "Follow latest jumps back to the newest bar and keeps the zoom") {
            let away = loaded(300).zoomed(by: 2, anchor: 0.5).panned(bars: -100)
            let back = away.followingLatest()
            try expectEqual(back.count, away.count)
            try expectEqual(back.first + back.count, 300)
            try expect(back.isFollowingLatest, "following")
        },
        Check(name: "New bars move a following window and leave a panned window alone") {
            let following = loaded(300).resized(total: 303)
            try expectEqual(following.first, 183)
            try expectEqual(following.count, 120)
            let panned = loaded(300).panned(bars: -40)
            let grown = panned.resized(total: 305)
            try expectEqual(grown.first, panned.first)
            try expect(!grown.isFollowingLatest, "still off the latest")
        },
        Check(name: "Prepending keeps exactly the same bars on screen") {
            let bars = ChartFixtures.bars(from: "2023-11-14T00:00:00Z", count: 300, step: 300)
            let older = ChartFixtures.bars(from: "2023-11-13T00:00:00Z", count: 100, step: 300)
            let merged = HistoryPaging.prepend(older, to: bars)
            try expectEqual(merged.added, 100)
            for viewport in [loaded(300), loaded(300).panned(bars: -60), loaded(300).panned(bars: -180)] {
                let after = viewport.prepending(merged.added)
                try expectEqual(Array(bars[viewport.range]), Array(merged.bars[after.range]))
                try expectEqual(after.count, viewport.count)
                try expectEqual(after.isFollowingLatest, viewport.isFollowingLatest)
            }
        },
        Check(name: "Dropping the oldest bars at the cap keeps a panned window on the same bars") {
            let viewport = loaded(300).panned(bars: -60)
            let shifted = viewport.resized(total: 298, shift: -2)
            try expectEqual(shifted.first, viewport.first - 2)
            try expect(!shifted.isFollowingLatest, "still off the latest")
        },
        Check(name: "Hover stays inside the window through pan, zoom and bar updates") {
            let hover = ChartHover(index: 250, pane: .price, yFraction: 0.4)
            let viewport = loaded(300).hovering(hover)
            try expectEqual(viewport.hover?.index, 250)
            try expectEqual(loaded(300).hovering(ChartHover(index: 5, pane: .price, yFraction: 3)).hover?.index, 180)
            try expectEqual(loaded(300).hovering(ChartHover(index: 5, pane: .price, yFraction: 3)).hover?.yFraction, 1)
            let panned = viewport.panned(bars: -150)
            try expect(panned.range.contains(panned.hover?.index ?? -1), "hover clamped into the window")
            try expectEqual(viewport.resized(total: 301).hover?.index, 250)
            try expectEqual(viewport.hovering(nil).hover, nil)
            try expectEqual(ChartViewport().hovering(hover).hover, nil)
        },
        Check(name: "Near the left edge only when the window is within 8 bars of the oldest bar") {
            try expect(!loaded(300).isNearLeftEdge, "newest window is far from the edge")
            try expect(loaded(300).panned(bars: -175).isNearLeftEdge, "5 bars from the edge")
            try expect(loaded(300).panned(bars: -10_000).isNearLeftEdge, "at the edge")
            try expect(!ChartViewport().isNearLeftEdge, "empty viewport")
        },
        Check(name: "Style and indicators persist as preferences and ignore unknown values") {
            let viewport = ChartViewport(style: .line, indicators: [.macd, .bollinger, .volume])
            let preferences = ChartPreferences(style: viewport.style, indicators: viewport.indicators)
            let data = try JSONEncoder().encode(preferences)
            let decoded = try JSONDecoder().decode(ChartPreferences.self, from: data)
            try expectEqual(decoded, preferences)
            try expectEqual(decoded.applying(to: ChartViewport()).indicators, [.macd, .bollinger, .volume])
            try expectEqual(decoded.applying(to: ChartViewport()).style, .line)
            let odd = try JSONDecoder().decode(ChartPreferences.self, from: Data(#"{"style":"renko","indicators":["ema20","nonsense","rsi"]}"#.utf8))
            try expectEqual(odd.style, .candles)
            try expectEqual(odd.indicators, [.ema20, .rsi])
            let empty = try JSONDecoder().decode(ChartPreferences.self, from: Data("{}".utf8))
            try expectEqual(Set(empty.indicators), Indicator.defaults)
        },
        Check(name: "Alert direction follows where the price sits relative to the last price") {
            try expectEqual(AlertDirection.automatic(target: 110, last: 100), .above)
            try expectEqual(AlertDirection.automatic(target: 90, last: 100), .below)
            try expectEqual(AlertDirection.automatic(target: 100, last: 100), .above)
        },
    ]
}
