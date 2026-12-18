package struct HamiltonianReport: Codable {
    package struct Walks: Codable {
        package var path: Route?
        package var cycle: Route?
        package var from: Route?
        package var between: Route?

        package init() {}
    }

    package var dirac: Bool
    package var ore: Bool
    package var hasPath: Bool
    package var hasCycle: Bool
    package var heuristicPath: Bool
    package var heuristicCycle: Bool
    package var backtracking: Walks
    package var heuristic: Walks
    package var ordered: Walks
    package var rereads: [String]

    package init(
        dirac: Bool,
        ore: Bool,
        hasPath: Bool,
        hasCycle: Bool,
        heuristicPath: Bool,
        heuristicCycle: Bool,
        backtracking: Walks,
        heuristic: Walks,
        ordered: Walks,
        rereads: [String]
    ) {
        self.dirac = dirac
        self.ore = ore
        self.hasPath = hasPath
        self.hasCycle = hasCycle
        self.heuristicPath = heuristicPath
        self.heuristicCycle = heuristicCycle
        self.backtracking = backtracking
        self.heuristic = heuristic
        self.ordered = ordered
        self.rereads = rereads
    }
}
