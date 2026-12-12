package enum PathRelation: String, CaseIterable {
    case transpose, relabel, subdivide, coalesce

    package var representation: String {
        switch self {
            case .transpose: "reversed view"
            case .relabel: "CSR with relabeled vertices and reversed edge insertion order"
            case .subdivide: "COO with a new vertex on every edge"
            case .coalesce: "adjacency matrix with the cheapest edge per ordered pair"
        }
    }
}

package struct PathMeasures: Codable, Equatable {
    package let hops: Int?
    package let reachesTarget: Bool
    package let dijkstraCost, aStarCost: Double?
    package let aStarRouteIsValid: Bool

    package init(hops: Int?, reachesTarget: Bool, dijkstraCost: Double?, aStarCost: Double?, aStarRouteIsValid: Bool) {
        self.hops = hops
        self.reachesTarget = reachesTarget
        self.dijkstraCost = dijkstraCost
        self.aStarCost = aStarCost
        self.aStarRouteIsValid = aStarRouteIsValid
    }
}

package struct PathRelationResult: Codable {
    package let original, transformed: PathMeasures

    package init(original: PathMeasures, transformed: PathMeasures) {
        self.original = original
        self.transformed = transformed
    }
}
