#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    /// A cost is enough to ask for distances, as it already is for a path.
    struct ShortDistanceFormTests {
        private let roads = WeightedGraph<String, UInt> {
            ("SF", "LA", 380)
            ("SF", "Vegas", 570)
            ("LA", "Vegas", 270)
            ("Vegas", "Phoenix", 300)
        }

        @Test func everyDistanceFromOneSource() {
            let distances = roads.shortestDistances(from: "SF", weight: .value)
            #expect(distances == ["SF": 0, "LA": 380, "Vegas": 570, "Phoenix": 870])
            #expect(distances == roads.shortestDistances(from: "SF", using: .dijkstra(weight: .value)))
        }

        @Test func everyDistanceFromTheNearestSource() {
            let distances = roads.shortestDistances(fromAnyOf: ["LA", "Vegas"], weight: .value)
            #expect(distances == ["LA": 0, "Vegas": 0, "Phoenix": 300])
        }

        @Test func distanceToAGoal() {
            let isDesert = { (city: String) in ["Vegas", "Phoenix"].contains(city) }
            #expect(roads.shortestDistance(from: "SF", until: isDesert, weight: .value) == 570)
            #expect(roads.shortestDistance(from: "Phoenix", until: { $0 == "SF" }, weight: .value) == nil)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            @Test func anAcyclicViewKeepsItsOwnForm() throws {
                // Its row is optional, because it also reports a missing source.
                let view = try #require(roads.acyclicView())
                let row = view.shortestDistances(from: "SF", weight: .value)
                #expect(row?["Phoenix"] == 870)
                let missing = view.shortestDistances(from: "Nowhere", weight: .value)
                #expect(missing == nil)
            }
        #endif
    }
#endif
