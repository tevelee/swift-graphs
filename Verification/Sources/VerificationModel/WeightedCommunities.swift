extension Input {
    /// Keeps twice the squared total strength and the resolution term within Int64.
    package var hasValidCommunityStrengths: Bool {
        edges.allSatisfy { (0 ... 65_535).contains($0.weight) }
    }
}

package struct WeightedCommunities: Codable, Equatable, Sendable {
    package enum Event: Codable, Equatable, Sendable {
        case start(Int)
        case move(vertex: Int, community: Int)
        case finish(phase: Int, modularity: Double)
        case improvement(Double)
    }

    package var groups: [[Int]]
    package var modularity: Double
    package var visits: [Int]
    package var strengths: [Int]
    package var events: [Event]
    package var reads: [Int]

    package init(groups: [[Int]], modularity: Double, visits: [Int], strengths: [Int], events: [Event], reads: [Int]) {
        self.groups = groups
        self.modularity = modularity
        self.visits = visits
        self.strengths = strengths
        self.events = events
        self.reads = reads
    }
}
