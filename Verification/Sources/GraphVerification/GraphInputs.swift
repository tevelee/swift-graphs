import VerificationEngine
import VerificationModel

extension Input {
    /// Bounds bucket counts and keeps flow and assignment costs exactly representable for authored inputs.
    static let maximumEdgeValue = 65_535

    var vertices: Range<Int> { 0 ..< count }

    func validate(for operation: GraphOperation) throws {
        let profile = operation.profile
        let op = operation.id
        guard isWellFormed else {
            if grid != nil {
                var withoutGrid = self
                withoutGrid.grid = nil
                if withoutGrid.isWellFormed {
                    throw Usage(
                        "invalid grid for \(op). Use a width in 1...8 and a unique cell ID in 0...63 for each vertex. "
                            + "Edges must join orthogonal neighbors, have positive weights and use each directed passage at most once"
                    )
                }
            }
            throw Usage("invalid graph for \(op). Check vertex IDs, ranks and the limits of 8 vertices, 64 edges and a parameter in 0...32")
        }
        if profile.needsEndpoints, source == nil {
            if profile.query == .allPairs, vertices.isEmpty { throw Usage("\(op) needs at least one vertex for its query") }
            throw Usage("\(op) requires a source vertex (from)")
        }
        if profile.needsEndpoints, target == nil { throw Usage("\(op) requires a target vertex (to)") }
        if operation.lane == .relations, !edges.allSatisfy({ (0 ... Self.maximumEdgeValue).contains($0.weight) }) {
            throw Usage("\(op) requires nonnegative edge weights within 0...\(Self.maximumEdgeValue)")
        }
        if profile.layout == .bipartite, profile.weightDomain == .signed,
            !edges.allSatisfy({ (-Self.maximumEdgeValue ... Self.maximumEdgeValue).contains($0.weight) })
        {
            throw Usage("\(op) requires assignment weights within -\(Self.maximumEdgeValue)...\(Self.maximumEdgeValue)")
        }
        if profile.query == .multiSource, sources == nil { throw Usage("\(op) needs a source list") }
        if operation.family == "weightedCommunities", !hasValidCommunityStrengths {
            throw Usage("Louvain strengths must be in 0...\(Self.maximumEdgeValue)")
        }
        if profile.query == .multiGoal, goals == nil { throw Usage("\(op) needs a goal list") }
        if profile.layout == .grid, grid == nil { throw Usage("\(op) needs a grid layout") }
        if profile.heuristic != .none {
            guard let h = heuristic, h.count == count, h.allSatisfy({ $0 >= 0 }), edges.allSatisfy({ $0.weight >= 0 }) else {
                throw Usage("\(op) needs a nonnegative estimate per vertex and nonnegative edge weights")
            }
            let bounds = distancesToGoals(profile.query == .multiGoal ? goals! : [target!])
            guard vertices.allSatisfy({ Double(h[$0]) <= (bounds[$0] ?? .infinity) }) else { throw Usage("inadmissible heuristic for \(op)") }
            if profile.heuristic == .consistent {
                guard edges.allSatisfy({ Double(h[$0.source]) <= Double($0.weight) + Double(h[$0.target]) }) else {
                    throw Usage("inconsistent heuristic for \(op)")
                }
            }
        }
        if profile.query == .flow, source == target || edges.contains(where: { $0.capacity < 0 }) { throw Usage("invalid flow input") }
        if profile.layout == .bipartite, edges.contains(where: { $0.source % 2 != 0 || $0.target % 2 != 1 }) { throw Usage("invalid bipartite input") }
        if profile.layout == .ring, count < 3 { throw Usage("a degree-two ring requires three vertices") }
    }
}
