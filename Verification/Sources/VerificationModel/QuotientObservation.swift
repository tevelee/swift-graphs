package struct QuotientObservation: Codable {
    package struct Link: Codable, Equatable {
        package let source: Int
        package let target: Int
        package var edges: [Int]

        package init(source: Int, target: Int, edges: [Int]) {
            self.source = source
            self.target = target
            self.edges = edges
        }
    }

    package struct Snapshot: Codable {
        package var keys: [Int] = []
        package var members: [[Int]] = []
        package var links: [Link] = []
        package var outgoing: [[Int]] = []
        package var incoming: [[Int]] = []
        package var listings = 0
        package var forward: [Int] = []
        package var reverse: [Int] = []

        package init() {}
    }

    package let groups: [[Int]]
    package let direct: Snapshot
    package let reduced: Snapshot
    package let initializations: Int
    package let visits: [Int]

    package init(groups: [[Int]], direct: Snapshot, reduced: Snapshot, initializations: Int, visits: [Int]) {
        self.groups = groups
        self.direct = direct
        self.reduced = reduced
        self.initializations = initializations
        self.visits = visits
    }
}
