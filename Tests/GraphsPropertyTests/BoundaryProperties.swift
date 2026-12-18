import Graphs
import Testing

@Suite(.replaySeed)
struct BoundaryProperties {
    @Test func incomingRowsKeepEveryOriginalEdge() {
        everyGraph(SmallGraphs.multi, "incoming index") { spec in
            let built = Built(spec)
            let indexed = built.graph.indexingIncomingEdges()
            for target in spec.vertices {
                let expected = spec.arcs.indices.filter { spec.arcs[$0].target == target }
                let actual = indexed.incomingEdges(of: built.vertices[target]).map(built.id).sorted()
                if actual != expected { return "incoming edge IDs at \(target) are \(actual), expected \(expected)" }
            }
            return nil
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func searchIncludesEveryVertexAtTheCostLimit() {
            everyGraph(SmallGraphs.weighted, "bounded search") { spec in
                let built = Built(spec)
                let weight = CostDefinition<AdjacencyList, Nonnegative<Double>>.nonnegative(built.weight)
                for source in spec.vertices {
                    let distances = spec.distances(from: source)
                    // Each finite distance is a boundary. This includes zero-cost
                    // continuations after the search first reaches the limit.
                    for limit in Set(distances.compactMap { $0 }).sorted() {
                        let expected = spec.vertices.filter { (distances[$0] ?? .max) <= limit }
                        let visits = built.graph.search(from: built.vertices[source], using: .uniformCostSearch(weight: weight).withinCost(Double(limit)))
                        let actual = visits.map { built.id($0.currentVertex) }.sorted()
                        if actual != expected { return "from \(source) within \(limit) reached \(actual), expected \(expected)" }
                    }
                }
                return nil
            }
        }
    #endif
}
