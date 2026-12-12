import VerificationEngine
import VerificationModel

func checkPathRelation(_ input: Input, _ strategy: String, _ output: JSON) throws {
    guard let relation = PathRelation(rawValue: strategy), let s = input.source, let t = input.target else { throw Usage("invalid path relation query") }
    let result = try output.decode(PathRelationResult.self)
    let hops = input.levels(from: s)[t]
    let cost = input.distances(from: s, arcs: input.edges).cost[t]
    func check(_ actual: PathMeasures, representation: String, hops: Int?) throws {
        let expected = PathMeasures(hops: hops, reachesTarget: hops != nil, dijkstraCost: cost, aStarCost: cost, aStarRouteIsValid: true)
        try require(actual == expected, "path measures differ on " + representation, expected, actual, pair: [s, t])
    }
    try check(result.original, representation: "adjacency list", hops: hops)
    try check(result.transformed, representation: relation.representation, hops: relation == .subdivide ? hops.map { 2 * $0 } : hops)
}
