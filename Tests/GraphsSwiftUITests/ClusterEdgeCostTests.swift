#if canImport(SwiftUI)
    import Graphs
    import GraphsSwiftUI
    import Testing

    struct ClusterEdgeCostTests {
        private enum Platform: EdgeProperty { static let defaultValue = 0 }

        @Test func visibleEdgesKeepStoredValuesAndComputedProperties() {
            let roads = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (0, 2, 7)
                (1, 2, 3)
                (2, 3, 2)
            }
            var reads = 0
            let annotated = roads.withEdgeProperty(for: Platform.self) { edge, graph in
                reads += 1
                return graph.source(of: edge) ?? -1
            }
            let view = GraphClusterProjection(annotated, groupedBy: { $0 / 2 }, expanded: [1])
            let departures = view.outgoingEdges(of: .summary(0))
            #expect(departures.map(view.costs(.value)) == [7, 3])
            #expect(view.edges().map(view.costs(.value)) == [7, 3, 2])
            #expect(reads == 0)
            let platforms = departures.map { edge in
                let properties = view[edge]
                return properties[Platform.self]
            }
            #expect(platforms == [0, 1])
            #expect(reads == 2)
        }

        @Test func projectedCostsUseOriginalEndpointsInEitherDirection() throws {
            let roads = WeightedGraph<Int, UInt> { (1, 2, 5) }
            let walk = roads.undirected()
            let view = GraphClusterProjection(walk, groupedBy: { $0 / 2 }, expanded: [])
            var reads = 0
            let departure = CostDefinition<WeightedGraph<Int, UInt>, Int> { edge, graph in
                reads += 1
                return graph.source(of: edge) ?? -1
            }
            let fare = view.costFromBase(walk.costFromBase(departure))
            let reverse = try #require(view.outgoingEdges(of: .summary(1)).first)
            #expect(reads == 0)
            #expect(view.base.source(of: view.baseEdge(for: reverse)) == 2)
            #expect(fare.costToExplore(reverse, view) == 1)
            #expect(reads == 1)
            #expect(view[reverse] == 5)
        }
    }
#endif
