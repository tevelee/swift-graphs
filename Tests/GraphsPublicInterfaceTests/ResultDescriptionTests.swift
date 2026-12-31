import Graphs
import Testing

/// Printing a result shows its answer, in the same order on every run.
struct ResultDescriptionTests {
    @Test func costsPrintTheirValue() {
        #expect("\(Cost.finite(3))" == "3")
        #expect("\(Cost<Int>.infinite)" == "∞")
        #expect("\(Nonnegative(2.5))" == "2.5")
    }

    @Test func groupsTakeOneLineEach() {
        let groups = [["App", "Core"], ["Test"]]
        #expect("\(VertexPartition(groups: groups))" == "App, Core\nTest")
        #expect("\(ConnectedComponentsResult(components: groups))" == "App, Core\nTest")
        #expect("\(StronglyConnectedComponentsResult(components: groups))" == "App, Core\nTest")
        #expect("\(CliqueDetectionResult(cliques: groups))" == "App, Core\nTest")
        #expect("\(CommunityDetectionResult(communities: groups, modularity: 0.5))" == "App, Core\nTest\nmodularity: 0.5")
        #expect("\(VertexPartition<String>(groups: []))" == "(empty)")
        #expect("\(VertexPartition(groups: [["App"], []]))" == "App\n(empty)")
    }

    @Test func ordersListTheirVertices() {
        #expect("\(VertexOrdering(orderedVertices: ["b", "c", "a"]))" == "b, c, a")
        #expect("\(TraversalResult(vertices: ["b", "a"], edges: ["ba"]))" == "b, a")
        #expect("\(TopologicalSortResult(sortedVertices: ["b", "a"]))" == "b, a")
        #expect("\(TopologicalSortResult<String>(sortedVertices: [], hasCycle: true, cycleVertices: ["a", "b"]))" == "cycle: a → b → a")
        #expect("\(TopologicalSortResult<String>(sortedVertices: ["c"], hasCycle: true))" == "cycle")
        #expect("\(TopologicalSortResult<String>(sortedVertices: []))" == "(empty)")
        #expect("\(Orbit(vertices: [1, 2, 4], cycleStart: 1))" == "1 → 2 → 4 → 2")
    }

    @Test func scoresAndColors() {
        #expect("\(CentralityResult(values: ["a": 0.5, "b": 2, "c": 1]))" == "b (2.0)\nc (1.0)\na (0.5)")
        #expect("\(CentralityResult<String>(values: [:]))" == "(empty)")
        #expect("\(GraphColoring(vertexColors: ["a": 1, "b": 0], isProper: true))" == "0: b\n1: a")
        #expect("\(GraphColoring(vertexColors: ["a": 0], isProper: false))" == "0: a\nnot proper")
    }

    @Test func distancesComeNearestFirst() {
        func paths(_ costs: [Int: Cost<Int>], cycle: Bool = false, complete: Bool = true) -> String {
            "\(SingleSourceShortestPaths<Int, String, Int>(distances: costs, predecessors: [:], hasNegativeCycle: cycle, isComplete: complete))"
        }
        #expect(paths([1: .finite(0), 10: .finite(4), 9: .finite(4), 2: .finite(3), 3: .infinite]) == "1 (0)\n2 (3)\n9 (4)\n10 (4)\n3 (∞)")
        #expect(paths([1: .finite(0)], cycle: true) == "1 (0)\nnegative cycle")
        #expect(paths([1: .finite(0)], complete: false) == "1 (0)\nincomplete")
    }

    @Test func allPairsShowOneRowPerSource() {
        let rows: [Int: [Int: Cost<Int>]] = [
            1: [1: .finite(0), 2: .finite(5), 3: .finite(2)],
            2: [1: .infinite, 2: .finite(0), 3: .finite(1)],
            3: [1: .infinite, 2: .infinite, 3: .finite(0)],
        ]
        let result = AllPairsShortestPaths<Int, String, Int>(distances: rows, predecessors: [:])
        #expect("\(result)" == "1 → 2 (5), 3 (2)\n2 → 3 (1)\n3")
    }

    @Test func cutsShowBothSides() {
        let cut = MinimumCutResult(cutWeight: 3, partitionA: ["b", "a"], partitionB: ["c"], cutEdges: [SimpleEdge(source: "a", destination: "c")])
        #expect("\(cut)" == "weight: 3\nsides: a, b | c\nedges: a → c")
        let points = ArticulationPointsResult(cutVertices: ["c", "b"], bridges: [SimpleEdge(source: "b", destination: "c")])
        #expect("\(points)" == "vertices: b, c\nbridges: b → c")
        #expect("\(ArticulationPointsResult<String, String>(cutVertices: [], bridges: []))" == "vertices: none\nbridges: none")
    }

    @Test func flowsSkipIdleEdges() {
        let ab = SimpleEdge(source: "a", destination: "b")
        let bc = SimpleEdge(source: "b", destination: "c")
        let ac = SimpleEdge(source: "a", destination: "c")
        let flow = MaximumFlowResult(
            flowValue: 4,
            edgeFlows: [bc: 4, ab: 4, ac: 0],
            residualCapacities: [ab: 0, bc: 1, ac: 0],
            cutEdges: [ab],
            sourceSideVertices: ["a"],
            sinkSideVertices: ["b", "c"]
        )
        #expect("\(flow)" == "flow: 4\na → b (4)\nb → c (4)")
        let cheapest = MinimumCostFlowResult<String, SimpleEdge<String>, Int>(flowValue: 4, totalCost: 9, edgeFlows: [bc: 4, ab: 4], isFeasible: true)
        #expect("\(cheapest)" == "flow: 4, cost: 9\na → b (4)\nb → c (4)")
        let short = MinimumCostFlowResult<String, SimpleEdge<String>, Int>(flowValue: 0, totalCost: 0, edgeFlows: [:], isFeasible: false)
        #expect("\(short)" == "flow: 0, cost: 0, demand not met")
    }

    @Test func matchingsListTheirPairs() {
        let matching = GeneralMatchingResult(vertices: ["d", "c", "b", "a", "e"], pairs: [(first: "d", second: "a", edge: 1)])
        #expect("\(matching)" == "d – a\nunmatched: b, c, e")
        #expect("\(Array(matching.edges()))" == "[d – a]")
        #expect("\(GeneralMatchingResult(vertices: ["a", "b"], pairs: [(first: "a", second: "b", edge: 1)]))" == "a – b")
        #expect("\(GeneralMatchingResult<String, Int>(vertices: [], pairs: []))" == "(empty)")
    }

    @Test func undirectedEdgesPrintTheirBase() {
        let roads = WeightedGraph<String, UInt> { ("A", "B", 4) }.undirected()
        #expect(roads.outgoingEdges(of: "A").map { "\($0)" } == ["A → B"])
        #expect(roads.outgoingEdges(of: "B").map { "\($0)" } == ["A → B (flipped)"])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func spanningForestsListTheirLinks() {
            let roads = WeightedGraph<String, UInt> {
                ("A", "B", 4)
                ("B", "C", 1)
                ("A", "C", 9)
            }.undirected()
            #expect("\(roads.minimumSpanningForest(weight: .value))" == "weight: 5\nB → C\nA → B")
            #expect(roads.minimumSpanningTree(weight: .value).map { "\($0)" } == "weight: 5\nB → C\nA → B")
        }

        @Test func bipartiteMatchingListsItsPairs() throws {
            let shifts = WeightedGraph<String, UInt> {
                ("Ana", "Mon", 1)
                ("Ben", "Mon", 1)
            }
            let matching = try #require(shifts.bipartiteView()).maximumMatching()
            #expect("\(matching)".hasSuffix(" – Mon\nunmatched: \(matching.unmatchedVertices.first ?? "")"))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func eccentricitiesListEveryVertex() {
            let line = InlineGraph(edges: [(1, 2), (2, 3), (2, 1), (3, 2)])
            #expect("\(line.distanceMetrics.eccentricities(using: .bfs()))" == "1 (2)\n2 (1)\n3 (2)\nradius: 1, diameter: 2")
        }
    #endif
}
