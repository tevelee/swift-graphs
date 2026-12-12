/// A returned path expressed entirely in input IDs.
public struct Route: Codable, Hashable, Sendable {
    /// Declared start of the path.
    public var source: Int
    /// Declared end of the path.
    public var destination: Int
    /// Ordered vertex IDs as returned by the algorithm.
    public var vertices: [Int]
    /// Original edge IDs, preserving the choice among parallel edges.
    public var edges: [Int]

    /// Keeps the declared endpoints independent of the vertex list so both can be checked.
    public init(source: Int, destination: Int, vertices: [Int], edges: [Int]) {
        self.source = source
        self.destination = destination
        self.vertices = vertices
        self.edges = edges
    }
}

/// A stable rule for reduction and the evidence needed to report it in any runner.
public struct PathIssue: Error, CustomStringConvertible {
    /// Rule violated by the returned path.
    public let rule: String
    /// Expected value in input IDs or cost units.
    public let expected: any Encodable & Sendable
    /// Value returned by the algorithm.
    public let actual: any Encodable & Sendable
    /// Offending edge, if applicable.
    public let edgeID: Int?
    /// Compact rendering for in-process checks.
    public var description: String { "\(rule), expected \(expected), got \(actual)" }

    fileprivate init(_ rule: String, _ expected: any Encodable & Sendable, _ actual: any Encodable & Sendable, edgeID: Int? = nil) {
        self.rule = rule
        self.expected = expected
        self.actual = actual
        self.edgeID = edgeID
    }
}

extension GraphSpec {
    /// After round k the table holds minimum costs for walks of at most k edges.
    /// An improvement on the last round witnesses a reachable negative cycle.
    public func boundedWalks<Cost: AdditiveArithmetic & Comparable>(
        from source: Int,
        weight: (Arc) -> Cost
    ) -> (cost: [Cost?], negativeCycle: Bool) {
        var cost = [Cost?](repeating: nil, count: vertexCount)
        cost[source] = .zero
        for _ in vertices {
            var next = cost
            for arc in arcs {
                guard let start = cost[arc.source] else { continue }
                let candidate = start + weight(arc)
                if next[arc.target].map({ candidate < $0 }) ?? true { next[arc.target] = candidate }
            }
            if next == cost { return (cost, false) }
            cost = next
        }
        return (cost, true)
    }

    /// Integer distances for bounded inputs without reachable negative cycles.
    public func distances(from source: Int) -> [Int?] {
        boundedWalks(from: source) { $0.weight }.cost
    }

    /// Checks continuity and original edge identity before using any returned ID as an index.
    public func walkCost(_ path: Route, from source: Int, to destination: Int) throws(PathIssue) -> Double {
        let pair = [source, destination]
        guard path.source == source, path.destination == destination else {
            throw PathIssue("wrong declared endpoints", pair, [path.source, path.destination])
        }
        guard path.vertices.first == source, path.vertices.last == destination else {
            throw PathIssue("wrong vertex endpoints", pair, path.vertices)
        }
        guard path.vertices.count == path.edges.count + 1 else {
            throw PathIssue("path vertex/edge counts disagree", path.edges.count + 1, path.vertices.count)
        }
        var cost = 0.0
        for (i, id) in path.edges.enumerated() {
            guard arcs.indices.contains(id) else { throw PathIssue("edge descriptor outside input", Array(arcs.indices), id) }
            let arc = arcs[id]
            guard arc.source == path.vertices[i], arc.target == path.vertices[i + 1] else {
                throw PathIssue("edge does not join consecutive vertices", [path.vertices[i], path.vertices[i + 1]], [arc.source, arc.target], edgeID: id)
            }
            cost += Double(arc.weight)
        }
        return cost
    }

    /// Accepts any minimum-cost route, including ties. A nil optimum means unreachable.
    public func validateShortestPath(_ path: Route?, from source: Int, to destination: Int, optimum: Double?) throws(PathIssue) {
        guard (path != nil) == (optimum != nil) else { throw PathIssue("wrong reachability", optimum != nil, path != nil) }
        guard let path, let optimum else { return }
        let cost = try walkCost(path, from: source, to: destination)
        guard cost == optimum else { throw PathIssue("path costs differ", optimum, cost) }
    }
}
