import VerificationEngine
import VerificationModel

extension Input {
    var vertices: Range<Int> { 0 ..< count }

    func validate(for operation: GraphOperation) throws {
        let profile = operation.profile
        let op = operation.id
        guard isWellFormed else { throw Usage("invalid graph for \(op)") }
        if profile.needsEndpoints, source == nil || target == nil { throw Usage("\(op) requires query endpoints") }
        if profile.query == .multiSource, sources == nil { throw Usage("\(op) needs a source list") }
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
