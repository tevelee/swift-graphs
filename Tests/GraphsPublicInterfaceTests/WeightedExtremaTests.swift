#if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_PATHFINDING)
    import Graphs
    import Testing

    /// A cost alone selects Dijkstra, as it does for `shortestPath` and `shortestDistances`.
    struct WeightedExtremaTests {
        private let roads = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("B", "C", 2)
            ("C", "A", 1)
            ("A", "C", 9)
        }

        @Test func aWeightIsEnough() {
            #expect(roads.distanceMetrics.eccentricity(of: "A", weight: .value) == .finite(6))
            #expect(roads.distanceMetrics.radius(weight: .value) == .finite(3))
            #expect(roads.distanceMetrics.diameter(weight: .value) == .finite(6))
            #expect(roads.distanceMetrics.eccentricities(weight: .value).values == ["A": .finite(6), "B": .finite(3), "C": .finite(5)])
        }

        @Test func matchesDijkstra() {
            #expect(
                roads.distanceMetrics.eccentricity(of: "B", weight: .value) == roads.distanceMetrics.eccentricity(of: "B", using: .dijkstra(weight: .value))
            )
            #expect(
                roads.distanceMetrics.eccentricities(weight: .value).values == roads.distanceMetrics.eccentricities(using: .dijkstra(weight: .value)).values
            )
        }

        @Test func anUnreachableVertexIsInfinitelyFar() {
            let oneWay = WeightedGraph<String, UInt> { ("A", "B", 4) }
            #expect(oneWay.distanceMetrics.eccentricity(of: "A", weight: .value) == .finite(4))
            #expect(oneWay.distanceMetrics.radius(weight: .value) == .finite(4))
            #expect(oneWay.distanceMetrics.diameter(weight: .value) == .infinite)
            #expect(oneWay.distanceMetrics.eccentricity(of: "Z", weight: .value) == nil)
        }

        @Test func signedWeightsAreMarkedNonnegative() {
            let trails = WeightedGraph<String, Double> {
                ("A", "B", 1.5)
                ("B", "A", 2)
            }
            #expect(trails.distanceMetrics.diameter(weight: .nonnegative(.value)) == .finite(2))
        }
    }
#endif
