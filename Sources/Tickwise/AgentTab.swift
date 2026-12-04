import AgentClient
import Foundation
import Observation

@MainActor
@Observable
final class AgentTab {
    let id: UUID
    let session = AgentSession()
    var composer = ComposerState()

    init(id: UUID) {
        self.id = id
    }
}
