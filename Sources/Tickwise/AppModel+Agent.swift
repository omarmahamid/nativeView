import AgentClient
import Foundation
import MarketCore

enum InspectorPanel: Equatable {
    case none
    case alerts
    case agent
}

extension AppModel {
    var agentChartLabel: String? {
        guard let symbol = chart.symbol, !chart.series.bars.isEmpty else { return nil }
        return "\(symbol.ticker) · \(chart.interval.rawValue) · \(chart.series.bars.count) bars"
    }

    func toggleInspector(_ panel: InspectorPanel) {
        inspector = inspector == panel ? .none : panel
    }

    func submitToAgent() {
        guard let submission = agent.composer.submit() else { return }
        if !sendToAgent(submission) { agent.composer.restore(submission.text) }
    }

    func analyzeChartWithAgent() {
        guard agentChartLabel != nil else { return }
        _ = sendToAgent(ComposerState.analysis())
        agent.composer.attachChart = false
    }

    @discardableResult
    func sendToAgent(_ submission: ComposerState.Submission) -> Bool {
        let attachment = publishAgentWorkspace()
        let blocks = AgentPrompt.blocks(for: submission, attachment: attachment, embeddedContext: agent.session.supportsEmbeddedContext)
        let attached = submission.attachChart && attachment != nil
        return agent.session.send(blocks, display: submission.text, attachment: attached ? agentChartLabel : nil)
    }

    private func publishAgentWorkspace() -> PromptAttachment? {
        let workspace = AgentWorkspace.standard()
        try? workspace.prepare()
        var attachment: PromptAttachment?
        if let symbol = chart.symbol, !chart.series.bars.isEmpty {
            let name = ChartExport.fileName(symbol: symbol, interval: chart.interval)
            let url = workspace.chartURL(fileName: name)
            if (try? workspace.writeChart(ChartExport.csv(chart.series), fileName: name)) != nil {
                let summary = ChartExport.summary(symbol: symbol, interval: chart.interval, series: chart.series, quote: store.quote(for: symbol), csvPath: url.path)
                attachment = PromptAttachment(name: name, summary: summary, fileURL: url)
            }
        }
        let snapshot = MarketSnapshot.make(
            generatedAt: Date(),
            selection: chart.symbol.map { ($0, chart.interval) },
            watchlist: watchlist,
            quotes: store.quotes,
            statuses: Dictionary(uniqueKeysWithValues: Venue.allCases.map { ($0, store.status(for: $0)) }),
            chartCSV: attachment?.fileURL.path
        )
        try? workspace.writeMarket(snapshot)
        return attachment
    }
}
