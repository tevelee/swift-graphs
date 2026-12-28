import Graphs
import Testing

struct EdgeSemanticsTests {
    @Test func filteredEdgesListEveryDirectionIfAnyRoadIsOneWay() throws {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        let c = roads.addVertex()
        let first = roads.addEdge(from: a, to: b)
        let oneWay = try #require(first)
        let reverse = roads.undirected().filterEdges { $0.flipped }
        #expect(reverse.edgeCount == 1)
        #expect(Array(reverse.edges()) == Array(reverse.outgoingEdges(of: b)))
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            #expect(reverse.flow(from: b, to: a).maximum(capacity: .uniform(1)).flowValue == 1)
        #endif

        roads.addEdge(from: b, to: c)
        roads.addEdge(from: c, to: c)
        let mixed = roads.undirected().filterEdges { $0.base != oneWay || $0.flipped }
        #expect(mixed.edgeCount == 5)
        #expect(Set(mixed.edges()) == Set(mixed.vertices().flatMap { mixed.outgoingEdges(of: $0) }))
        let symmetric = mixed.filterVertices { $0 != a }
        #expect(symmetric.exposesBothIncidences)
        #expect(symmetric.edgeCount == 2)
        #expect(Set(symmetric.edges().map(\.base)).count == 2)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
        @Test func retainingOnlyTheReverseIncidencesPreservesNonplanarity() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 6).map { _ in graph.addVertex() }
            for left in vertices.prefix(3) {
                for right in vertices.suffix(3) {
                    graph.addEdge(from: left, to: right)
                }
            }
            let reverse = graph.undirected().filterEdges { $0.flipped }
            #expect(reverse.edgeCount == 9)
            #expect(Array(reverse.edges()).count == 9)
            #expect(!reverse.isPlanar())
            #expect(!reverse.snapshot().isPlanar())
        }
    #endif

    @Test func filteringWithoutAVertexListUsesTheOtherEndpoint() {
        struct Road: UndirectedIncidenceGraph, EdgeListGraph {
            typealias VertexDescriptor = Bool
            typealias EdgeDescriptor = Bool
            func edges() -> [Bool] { [false] }
            var edgeCount: Int { 1 }
            func outgoingEdges(of vertex: Bool) -> [Bool] { [vertex] }
            func outDegree(of vertex: Bool) -> Int { 1 }
            func source(of edge: Bool) -> Bool? { edge }
            func destination(of edge: Bool) -> Bool? { !edge }
            func edgeIdentity(of edge: Bool) -> Int { 0 }
        }
        let reverse = Road().filterEdges { $0 }
        #expect(!reverse.exposesBothIncidences)
        #expect(Array(reverse.edges()) == [true])
        #expect(Road().filterEdges { _ in true }.exposesBothIncidences)
    }
}

extension EdgeSemanticsTests {
    private struct Road: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Bool
        typealias EdgeDescriptor = Bool
        func vertices() -> [Bool] { [false, true] }
        var vertexCount: Int { 2 }
        func edges() -> [Bool] { [false] }
        var edgeCount: Int { 1 }
        func outgoingEdges(of vertex: Bool) -> [Bool] { [vertex] }
        func outDegree(of vertex: Bool) -> Int { 1 }
        func source(of edge: Bool) -> Bool? { edge }
        func destination(of edge: Bool) -> Bool? { !edge }
        func edgeIdentity(of edge: Bool) -> Int { 0 }
    }

    @Test func customResultsRecognizeBothIncidencesWithoutListingTheRoadTwice() {
        let road = Road()
        let bridges = ArticulationPointsResult(in: road, cutVertices: [], bridges: [false])
        let cut = MinimumCutResult(in: road, cutWeight: 1, partitionA: [false], partitionB: [true], cutEdges: [true])
        #expect(bridges.bridges == [false])
        #expect(cut.cutEdges == [true])
        for edge in [false, true] {
            #expect(bridges.isBridge(edge))
            #expect(cut.isCutEdge(edge))
        }
        let oneWay = road.filterEdges { $0 }
        let directed = MinimumCutResult(in: oneWay, cutWeight: 1, partitionA: [true], partitionB: [false], cutEdges: [true])
        #expect(directed.isCutEdge(true) && !directed.isCutEdge(false))
        let exact = ArticulationPointsResult<Bool, Bool>(cutVertices: [], bridges: [false])
        #expect(!exact.isBridge(true))
    }

    @Test func eitherIncidenceFindsTheSameSavedCutAndBridges() {
        let road = Road()
        func cut(_ edge: Bool) -> MinimumCutResult<Bool, Bool, Int> {
            .init(in: road, cutWeight: 1, partitionA: [false], partitionB: [true], cutEdges: [edge])
        }
        let forward = ArticulationPointsResult(in: road, cutVertices: [], bridges: [false])
        let reverse = ArticulationPointsResult(in: road, cutVertices: [], bridges: [true])
        #expect(cut(false).hashValue == cut(true).hashValue)
        #expect(forward.hashValue == reverse.hashValue)
        let plans = [cut(false): forward]
        #expect(plans[cut(true)] == reverse)
        #expect(Set([forward, reverse]).count == 1)
    }

    @Test func cutMembershipPreservesParallelIncidencesAndExcludesOtherRoads() {
        let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2), (0, 1, 3), (1, 2, 8)]).undirected()
        let crossing = Array(graph.outgoingEdges(of: 0))
        let cut = MinimumCutResult(in: graph, cutWeight: 5, partitionA: [0], partitionB: [1, 2], cutEdges: crossing)
        #expect(cut.cutEdges == crossing)
        #expect(cut.cutEdges.count == 2)
        for edge in graph.outgoingEdges(of: 1) {
            #expect(cut.isCutEdge(edge) == (graph.destination(of: edge) == 0))
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func aBridgeHasBothClientDescriptors() {
            let result = Road().articulationPoints()
            #expect(result == ArticulationPointsResult(in: Road(), cutVertices: result.cutVertices, bridges: result.bridges))
            #expect(result.bridges.count == 1)
            #expect(result.isBridge(false))
            #expect(result.isBridge(true))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func cutAndForestMembershipRespectClientIdentities() throws {
            let cut = try #require(Road().minimumCut(weight: .uniform(1)))
            let copy = MinimumCutResult(
                in: Road(),
                cutWeight: cut.cutWeight,
                partitionA: cut.partitionA,
                partitionB: cut.partitionB,
                cutEdges: cut.cutEdges
            )
            #expect(copy == cut)
            #expect(cut.cutEdges.count == 1)
            #expect(cut.isCutEdge(false))
            #expect(cut.isCutEdge(true))

            let graph = Road()
            for tree in [
                graph.minimumSpanningForest(using: .kruskal(weight: .uniform(1))),
                graph.minimumSpanningForest(using: .prim(weight: .uniform(1))),
                graph.minimumSpanningForest(using: .boruvka(weight: .uniform(1))),
            ] {
                #expect(tree.edgeCount == 1)
                #expect(tree.contains(edge: false))
                #expect(tree.contains(edge: true))
            }
        }

        @Test func membershipRespectsParallelAndHiddenIncidences() throws {
            var roads = AdjacencyList()
            let a = roads.addVertex()
            let b = roads.addVertex()
            roads.addEdge(from: a, to: b)
            roads.addEdge(from: a, to: b)
            let graph = roads.undirected()
            let forest = graph.minimumSpanningForest(weight: .uniform(1))
            let selected = try #require(forest.edges().first)
            for edge in graph.outgoingEdges(of: b) {
                #expect(forest.contains(edge: edge) == (selected.base == edge.base))
            }
            let directed = graph.filterEdges { $0.flipped }
            let cut = try #require(directed.minimumCut(weight: .uniform(1)))
            for edge in graph.outgoingEdges(of: a) { #expect(!cut.isCutEdge(edge)) }
            for edge in graph.outgoingEdges(of: b) { #expect(cut.isCutEdge(edge)) }
        }
    #endif
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension EdgeSemanticsTests {
        @Test func bellmanFordRelaxesAnUndirectedRoadInReverse() throws {
            var roads = AdjacencyList()
            let a = roads.addVertex()
            let b = roads.addVertex()
            roads.addEdge(from: a, to: b)
            let graph = roads.undirected()
            let path = try #require(graph.shortestPath(from: b, to: a, using: .bellmanFord(weight: .uniform(1))))
            #expect(path.vertices == [b, a])
            #expect(path.edges == Array(graph.outgoingEdges(of: b)))
            #expect(graph.shortestPath(from: b, to: a, using: .bellmanFord(weight: .uniform(-1))) == nil)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension EdgeSemanticsTests {
        @Test func productEdgeCountsIncludeBothOrientations() {
            func check<G: IncidenceGraph & EdgeListGraph & VertexListGraph>(_ product: G) {
                let count = Array(product.edges()).count
                #expect(product.edgeCount == count)
                #expect(product.vertices().reduce(0) { $0 + product.outDegree(of: $1) } == count)
            }
            func checkFactors<G: IncidenceGraph & EdgeListGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                let products = graph.products(with: graph)
                check(products.cartesian())
                check(products.tensor())
                check(products.strong())
                check(products.lexicographic())
            }
            var roads = AdjacencyList()
            checkFactors(roads.undirected())
            let a = roads.addVertex()
            let b = roads.addVertex()
            roads.addEdge(from: a, to: b)
            checkFactors(roads.undirected())
            roads.addEdge(from: a, to: b)
            roads.addEdge(from: b, to: b)
            checkFactors(roads.undirected())
            checkFactors(roads.undirected().filterEdges { $0.flipped })
            check(roads.products(with: roads.undirected()).cartesian())
        }
    }
#endif

extension EdgeSemanticsTests {
    @Test func totalDegreeCountsAnUndirectedIncidenceOnlyOnce() {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        roads.addEdge(from: a, to: b)
        let graph = roads.undirected()
        #expect(graph.degree(of: a) == 1)
        #expect(graph.isLeaf(vertex: b))
        #expect(graph.reversed().isLeaf(vertex: a))
        #expect(graph.memoized().isLeaf(vertex: b))
        #expect(graph.filterEdges { $0.flipped }.isLeaf(vertex: b))
        #expect(graph.filterVertices { $0 == a }.isIsolated(vertex: a))
        roads.addEdge(from: a, to: a)
        #expect(roads.undirected().degree(of: a) == 3)
        #expect(roads.degree(of: a) == 3)
        #expect(roads.undirected().filterEdges { $0.flipped }.degree(of: a) == 3)
    }
}

extension EdgeSemanticsTests {
    @Test func snapshotsRetainEachDirectedStepOfAnUndirectedRoad() {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        roads.addEdge(from: a, to: b)
        let graph = roads.undirected()
        let copy = graph.snapshot()
        #expect(graph.isTree())
        #expect(copy.edgeCount == 2)
        #expect(copy.isCyclic())
        #expect(!copy.isTree())
        #expect(Array(copy.edges()) == graph.vertices().flatMap { graph.outgoingEdges(of: $0) })
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension EdgeSemanticsTests {
        @Test func repeatedDescriptorsContributeToTheSameFlowEntry() {
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (0, 2), (0, 2)])
            let used = SimpleEdge(source: 0, destination: 1)
            let unused = SimpleEdge(source: 0, destination: 2)
            let result = graph.flow(from: 0, to: 1).maximum(capacity: .uniform(1))
            #expect(result.flowValue == 2)
            #expect(result.flow(through: used) == 2)
            #expect(result.residualCapacity(of: unused) == 2)
            var loads = DictionaryPropertyMap<SimpleEdge<Int>, Int>(defaultValue: -1)
            _ = graph.flow(from: 0, to: 1).maximum(capacity: .uniform(1), storingEdgeFlowsIn: &loads)
            #expect(loads[used] == 2)
            #expect(loads[unused] == 0)
        }
    }
#endif

extension EdgeSemanticsTests {
    @Test func inlineRemovalAppliesToAllEqualOccurrences() {
        var graph = InlineGraph(edges: [(0, 1), (0, 1), (1, 0)])
        graph.remove(edge: SimpleEdge(source: 0, destination: 1))
        #expect(graph.edges() == [SimpleEdge(source: 1, destination: 0)])
    }
}

extension EdgeSemanticsTests {
    @Test func weakNeighborsSeparateDirectionFromMultiplicity() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: c, to: a)
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: a)
        graph.addEdge(from: a, to: a)
        #expect(Array(graph.weakNeighbors(of: a)) == [b, a, c])
        #expect(Array(graph.memoized().weakNeighbors(of: a)) == [b, a, c])
        #expect(Array(graph.successors(of: a)) == [b, b, a])
        #expect(Array(graph.adjacentVertices(of: a)) == [b, b, a])
        #expect(Array(graph.predecessors(of: a)) == [c, b, a])
        #expect(graph.outDegree(of: a) + graph.inDegree(of: a) == 6)
    }

    @Test func anOutgoingOnlyGraphIndexesDistinctWeakNeighborsInFirstEncounterOrder() {
        var graph = InlineGraph(edges: [(2, 0), (0, 1), (0, 1), (1, 0), (0, 0)])
        graph.addVertex(3)
        let neighbors = graph.weakNeighborIndex()
        #expect(Array(neighbors[0] ?? []) == [2, 1, 0])
        #expect(neighbors[3]?.isEmpty == true)
        #expect(Array(graph.adjacentVertices(of: 0)) == [1, 1, 0])
        #expect(graph.memoized().weakNeighborIndex() == neighbors)
    }
}

extension EdgeSemanticsTests {
    /// Reads one road from A to B through any representation.
    private func expectOneWay<G: AdjacencyGraph & IncidenceGraph>(_ graph: G, from a: G.VertexDescriptor, to b: G.VertexDescriptor)
    where G.VertexDescriptor: Hashable {
        #expect(Array(graph.adjacentVertices(of: a)) == [b], "\(G.self)")
        #expect(Array(graph.adjacentVertices(of: b)).isEmpty, "\(G.self)")
        #expect(Array(graph.memoized().adjacentVertices(of: b)).isEmpty, "\(G.self)")
    }

    private func expectOneWay<G: AdjacencyGraph & IncidenceGraph & MutableGraph>(_ empty: G) where G.VertexDescriptor: Hashable {
        var graph = empty
        let (a, b) = (graph.addVertex(), graph.addVertex())
        _ = graph.addEdge(from: a, to: b)
        expectOneWay(graph, from: a, to: b)
    }

    @Test func everyRepresentationFollowsTheDirectionOfARoad() {
        expectOneWay(AdjacencyList())
        expectOneWay(AdjacencyMatrix())
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            expectOneWay(AdjacencyListWithEdges(edgeStorage: CSREdgeStorage()))
            expectOneWay(AdjacencyListWithEdges(edgeStorage: COOEdgeStorage()))
        #endif
        expectOneWay(InlineGraph(edges: [("A", "B")]), from: "A", to: "B")
        expectOneWay(WeightedGraph<String, UInt> { ("A", "B", 1) }, from: "A", to: "B")
        #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
            expectOneWay(PathGraph(vertexCount: 2), from: 0, to: 1)
        #endif

        let bothWays = WeightedGraph<String, UInt> { ("A", "B", 1) }.undirected().memoized()
        #expect(bothWays.adjacentVertices(of: "A") == ["B"])
        #expect(bothWays.adjacentVertices(of: "B") == ["A"])
    }
}
