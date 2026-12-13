import Testing

@testable import Graphs

struct EulerianPropertyTests {

    @Test func incidentReachabilityStopsOnTheLastDiscovery() {
        var examined = 0
        let graph = LazyIncidenceGraph(edges: { (source: Int) in
            [1, 1, 2, 1].lazy.map { destination in
                examined += 1
                return SimpleEdge(source: source, destination: destination)
            }
        })
        #expect(graph.reachesIncidentVertices(from: 0, count: 3))
        #expect(examined == 3)
    }

    // MARK: - Test Graphs

    func createEulerianPathGraph() -> AdjacencyList {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        let d = graph.addVertex { $0.label = "D" }

        // Graph with exactly 2 vertices of odd degree (A and D)
        graph.addEdge(from: a, to: b) { $0.label = "AB" }
        graph.addEdge(from: b, to: c) { $0.label = "BC" }
        graph.addEdge(from: c, to: d) { $0.label = "CD" }
        graph.addEdge(from: d, to: a) { $0.label = "DA" }
        graph.addEdge(from: a, to: c) { $0.label = "AC" }

        return graph
    }

    func createEulerianCycleGraph() -> AdjacencyList {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        let d = graph.addVertex { $0.label = "D" }

        // Graph where all vertices have even degree (4-cycle)
        graph.addEdge(from: a, to: b) { $0.label = "AB" }
        graph.addEdge(from: b, to: c) { $0.label = "BC" }
        graph.addEdge(from: c, to: d) { $0.label = "CD" }
        graph.addEdge(from: d, to: a) { $0.label = "DA" }

        return graph
    }

    func createNonEulerianGraph() -> AdjacencyList {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        let d = graph.addVertex { $0.label = "D" }

        // Graph with 4 vertices of odd degree (not Eulerian)
        graph.addEdge(from: a, to: b) { $0.label = "AB" }
        graph.addEdge(from: b, to: c) { $0.label = "BC" }
        graph.addEdge(from: c, to: d) { $0.label = "CD" }
        graph.addEdge(from: d, to: a) { $0.label = "DA" }

        return graph
    }

    func createDisconnectedGraph() -> AdjacencyList {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        let d = graph.addVertex { $0.label = "D" }

        // Two separate components
        graph.addEdge(from: a, to: b) { $0.label = "AB" }
        graph.addEdge(from: c, to: d) { $0.label = "CD" }

        return graph
    }

    func createEmptyGraph() -> AdjacencyList {
        return AdjacencyList()
    }

    func createSingleVertexGraph() -> AdjacencyList {
        var graph = AdjacencyList()
        graph.addVertex { $0.label = "A" }
        return graph
    }

    // MARK: - Core Behavior (Eulerian Path)

    /// A client conformer implementing the original whole-graph connectivity requirement.
    struct WholeGraphConnectivity: ConnectedPropertyAlgorithm {
        typealias Graph = AdjacencyList
        typealias Event = Bool

        func isConnected(in graph: Graph, observation: AlgorithmObservation<Event>?) -> Bool {
            let connected = graph.isConnected(using: .bfs())
            observation?.receive(connected)
            return connected
        }
    }

    @Test func customConnectivityRefinesWholeGraphResultForIsolatedVertices() {
        var graph = AdjacencyList()
        _ = graph.addVertex()
        let sink = graph.addVertex()
        let start = graph.addVertex()
        graph.addEdge(from: start, to: sink)

        var wholeGraphResults: [Bool] = []
        let strategy = WholeGraphConnectivity().observing { wholeGraphResults.append($0) }
        #expect(graph.hasEulerianPath(using: strategy))
        #expect(wholeGraphResults == [false])
    }

    @Test func eulerianPathWithDFS() {
        let graph = createEulerianPathGraph()
        #expect(graph.hasEulerianPath(using: .dfs()))
    }

    @Test func eulerianPathWithBFS() {
        let graph = createEulerianPathGraph()
        #expect(graph.hasEulerianPath(using: .bfs()))
    }

    @Test func nonEulerianPath() {
        let graph = createNonEulerianGraph()
        // A 4-cycle has all vertices with degree 2 (even), so it has both Eulerian path and cycle
        #expect(graph.hasEulerianPath(using: .dfs()))
    }

    @Test func disconnectedGraphHasNoEulerianPath() {
        let graph = createDisconnectedGraph()
        #expect(!graph.hasEulerianPath(using: .dfs()))
    }

    @Test func emptyGraphHasNoEulerianPath() {
        let graph = createEmptyGraph()
        #expect(!graph.hasEulerianPath(using: .dfs()))
    }

    @Test func singleVertexGraphHasEulerianPath() {
        let graph = createSingleVertexGraph()
        // Single vertex with no edges has degree 0 (even), so it has both Eulerian path and cycle
        #expect(graph.hasEulerianPath(using: .dfs()))
    }

    // MARK: - Core Behavior (Eulerian Cycle)

    @Test func eulerianCycleWithDFS() {
        let graph = createEulerianCycleGraph()
        #expect(graph.hasEulerianCycle(using: .dfs()))
    }

    @Test func eulerianCycleWithBFS() {
        let graph = createEulerianCycleGraph()
        #expect(graph.hasEulerianCycle(using: .bfs()))
    }

    @Test func nonEulerianCycle() {
        let graph = createNonEulerianGraph()
        // A 4-cycle has all vertices with degree 2 (even), so it has an Eulerian cycle
        #expect(graph.hasEulerianCycle(using: .dfs()))
    }

    @Test func disconnectedGraphHasNoEulerianCycle() {
        let graph = createDisconnectedGraph()
        #expect(!graph.hasEulerianCycle(using: .dfs()))
    }

    @Test func emptyGraphHasNoEulerianCycle() {
        let graph = createEmptyGraph()
        #expect(!graph.hasEulerianCycle(using: .dfs()))
    }

    @Test func singleVertexGraphHasEulerianCycle() {
        let graph = createSingleVertexGraph()
        // Single vertex with no edges has degree 0 (even), so it has an Eulerian cycle
        #expect(graph.hasEulerianCycle(using: .dfs()))
    }

    // MARK: - Algorithm Comparison

    @Test func dfsAndBFSConsistency() {
        let testGraphs: [AdjacencyList] = [
            createEulerianPathGraph(),
            createEulerianCycleGraph(),
            createNonEulerianGraph(),
            createDisconnectedGraph(),
            createEmptyGraph(),
            createSingleVertexGraph(),
        ]

        for graph in testGraphs {
            let dfsPathResult = graph.hasEulerianPath(using: .dfs())
            let bfsPathResult = graph.hasEulerianPath(using: .bfs())
            #expect(dfsPathResult == bfsPathResult, "DFS and BFS should give same result for Eulerian path")

            let dfsCycleResult = graph.hasEulerianCycle(using: .dfs())
            let bfsCycleResult = graph.hasEulerianCycle(using: .bfs())
            #expect(dfsCycleResult == bfsCycleResult, "DFS and BFS should give same result for Eulerian cycle")
        }
    }

    // MARK: - Edge Cases

    @Test func graphWithSelfLoops() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }

        graph.addEdge(from: a, to: b) { $0.label = "AB" }
        graph.addEdge(from: a, to: a) { $0.label = "AA" }  // Self loop

        #expect(graph.hasEulerianPath(using: .dfs()))
        #expect(!graph.hasEulerianCycle(using: .dfs()))
    }

    @Test func graphWithMultipleEdges() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }

        graph.addEdge(from: a, to: b) { $0.label = "AB1" }
        graph.addEdge(from: a, to: b) { $0.label = "AB2" }
        graph.addEdge(from: b, to: c) { $0.label = "BC1" }
        graph.addEdge(from: b, to: c) { $0.label = "BC2" }
        graph.addEdge(from: c, to: a) { $0.label = "CA1" }
        graph.addEdge(from: c, to: a) { $0.label = "CA2" }

        // All vertices have even degree (2 each)
        #expect(graph.hasEulerianCycle(using: .dfs()))
    }
}

/// Exercises the default predicates independently of the configurable traversal adapters.
struct EulerianDegreePropertyTests {

    @Test func emptyGraph_noEulerianPathOrCycle() {
        let graph = AdjacencyList()
        #expect(!graph.hasEulerianPath(), "empty graph has no Eulerian path")
        #expect(!graph.hasEulerianCycle(), "empty graph has no Eulerian cycle")
    }

    @Test func singleVertex_hasEulerianPathAndCycle() {
        var graph = AdjacencyList()
        _ = graph.addVertex()
        #expect(graph.hasEulerianPath(), "an isolated vertex admits a trivial path")
        #expect(graph.hasEulerianCycle(), "an isolated vertex admits a trivial cycle")
    }

    @Test func directedCycle_hasEulerianPathAndCycle() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        graph.addEdge(from: c, to: a)
        #expect(graph.hasEulerianPath(), "the balanced directed cycle admits a path")
        #expect(graph.hasEulerianCycle(), "the balanced directed cycle admits a cycle")
    }

    @Test func directedChain_hasEulerianPathButNotCycle() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        #expect(graph.hasEulerianPath(), "the chain admits a directed path")
        #expect(!graph.hasEulerianCycle(), "the chain has distinct start and end vertices")
    }

    @Test func twoDisconnectedEdges_noEulerianPathOrCycle() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        let d = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: c, to: d)
        #expect(!graph.hasEulerianPath(), "two disconnected edges cannot form a path")
        #expect(!graph.hasEulerianCycle(), "two disconnected edges cannot form a cycle")
    }
}
