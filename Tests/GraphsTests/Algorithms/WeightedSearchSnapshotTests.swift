#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Testing

    @testable import Graphs

    struct WeightedSearchSnapshotTests {
        @Test func retainedVisitsKeepTheDistanceAndPredecessorAtRelaxation() throws {
            var graph = AdjacencyList()
            let start = graph.addVertex()
            let via = graph.addVertex()
            let end = graph.addVertex()
            let direct = try #require(graph.addEdge(from: start, to: end) { $0.weight = 9 })
            graph.addEdge(from: start, to: via) { $0.weight = 1 }
            let shortcut = try #require(graph.addEdge(from: via, to: end) { $0.weight = 2 })
            let weight: CostDefinition<AdjacencyList, Double> = .property(\.weight)

            func check<S: Sequence>(_ visits: S) throws
            where S.Element: ShortestPathResult<AdjacencyList.VertexDescriptor, AdjacencyList.EdgeDescriptor, Double> {
                var iterator = visits.makeIterator()
                let initialVisit = iterator.next()
                let improvedVisit = iterator.next()
                let first = try #require(initialVisit)
                let second = try #require(improvedVisit)
                #expect(first.distance(to: end) == .finite(9))
                #expect(first.predecessorEdge(of: end) == direct)
                #expect(second.distance(to: end) == .finite(3))
                #expect(second.predecessorEdge(of: end) == shortcut)
            }

            try check(DijkstraVisits(on: graph, from: start, weight: .nonnegative(weight)))
            try check(UniformCostSearchVisits(on: graph, from: start, weight: .nonnegative(weight)))
            try check(AStarVisits(on: graph, from: start, weight: .nonnegative(weight), heuristic: .uniform(0.0), calculateTotalCost: +))
        }

        @Test func callerSuppliedPropertyKeysAreUsedByEveryResult() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let addedEdge = graph.addEdge(from: a, to: b)
            let edge = try #require(addedEdge)
            var properties = graph.makeVertexMap(default: VertexPropertyValues())
            properties[b][CustomDistance.self] = .finite(7)
            properties[b][CustomPredecessor.self] = edge

            func check<R: ShortestPathResult>(_ result: R)
            where R.Vertex == AdjacencyList.VertexDescriptor, R.Edge == AdjacencyList.EdgeDescriptor, R.Weight == Double {
                #expect(result.distance(to: b) == .finite(7))
                #expect(result.predecessorEdge(of: b) == edge)
            }
            check(
                DijkstraVisits<AdjacencyList, Nonnegative<Double>>.Visit(
                    source: a,
                    currentVertex: b,
                    distanceProperty: CustomDistance.self,
                    predecessorEdgeProperty: CustomPredecessor.self,
                    propertyMap: properties
                )
            )
            check(
                UniformCostSearchVisits<AdjacencyList, Nonnegative<Double>>.Visit(
                    source: a,
                    currentVertex: b,
                    distanceProperty: CustomDistance.self,
                    predecessorEdgeProperty: CustomPredecessor.self,
                    propertyMap: properties
                )
            )
            check(
                AStarVisits<AdjacencyList, Nonnegative<Double>, Double, Double>.Visit(
                    source: a,
                    currentVertex: b,
                    gScoreProperty: CustomDistance.self,
                    predecessorEdgeProperty: CustomPredecessor.self,
                    propertyMap: properties
                )
            )
        }

        private enum CustomDistance: VertexProperty {
            static let defaultValue: Cost<Double> = .infinite
        }
        private enum CustomPredecessor: VertexProperty {
            static let defaultValue: AdjacencyList.EdgeDescriptor? = nil
        }
    }
#endif
