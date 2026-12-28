import Graphs
import Testing

struct GraphViewCompositionTests {
    private enum Toll: EdgeProperty { static let defaultValue = 0 }
    private enum StopNumber: VertexProperty { static let defaultValue = 0 }

    @Test func filteringBeforeReversalPreservesMembershipAndProperties() throws {
        var roads = AdjacencyList()
        let a = roads.addVertex { $0[StopNumber.self] = 5 }
        let b = roads.addVertex()
        let closed = roads.addVertex()
        let kept = try #require(roads.addEdge(from: a, to: b) { $0[Toll.self] = 7 })
        let blockedEdge = roads.addEdge(from: a, to: b)
        let blocked = try #require(blockedEdge)
        let hiddenEdge = roads.addEdge(from: closed, to: b)
        let hidden = try #require(hiddenEdge)
        let view = roads.filtered(includeVertex: { $0 != closed }, includeEdge: { $0 != blocked })
        let reversed = view.reversed()

        #expect(Array(view.edges()) == [kept])
        #expect(Array(view.incomingEdges(of: b)) == [kept])
        #expect(Array(reversed.outgoingEdges(of: b)) == [kept])
        #expect(view.inDegree(of: closed) == 0)
        #expect(view.source(of: hidden) == nil)
        #expect(view.destination(of: hidden) == nil)
        #expect(reversed[kept][Toll.self] == 7)
        #expect(reversed[a][StopNumber.self] == 5)
        let priced = reversed.withVertexProperty(for: StopNumber.self) { _, _ in 12 }
        #expect(priced[kept][Toll.self] == 7)
        #expect(priced[a][StopNumber.self] == 12)
    }

    @Test func transparentViewsPreserveSingleAndParallelUndirectedEdges() throws {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        let first = try #require(roads.addEdge(from: a, to: b) { $0[Toll.self] = 7 })
        let trail = roads.undirected()
        let cached = trail.memoized()
        let priced = cached.withEdgeProperty(for: Toll.self) { edge, graph in graph[edge][Toll.self] + 1 }
        let named = priced.withVertexProperty(for: StopNumber.self) { _, _ in 42 }
        let reverse = try #require(trail.outgoingEdges(of: b).first { $0.base == first })
        #expect(trail[reverse][Toll.self] == 7)
        #expect(named[reverse][Toll.self] == 8)
        #expect(!cached.isCyclic())
        #expect(!named.reversed().isCyclic())
        #expect(named.isTree(using: .singlePass()))
        #expect(!named.eulerian.hasCycle())

        roads.addEdge(from: a, to: b)
        #expect(roads.undirected().memoized().isCyclic())
        #expect(roads.undirected().memoized().eulerian.hasCycle())
    }

    @Test func loopsAndReciprocalEdgesKeepTheirStoredIdentity() {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        roads.addEdge(from: a, to: a)
        #expect(roads.undirected().memoized().eulerian.hasCycle())
        roads.addEdge(from: a, to: b)
        roads.addEdge(from: b, to: a)
        let trail = roads.undirected().memoized()
        #expect(trail.edgeCount == 3)
        #expect(trail.eulerian.hasCycle())
        #expect(trail.isCyclic())
    }

    #if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_CONNECTIVITY)
        /// The filter hides one incidence of each road, so the view is the directed graph again. Algorithms that
        /// took it for undirected read only outgoing edges and gave a and b the same color.
        @Test func anEdgeFilterThatKeepsOneDirectionLeavesOneWayRoads() throws {
            func expectOneWayRoad<G: UndirectedIncidenceGraph & BidirectionalGraph & VertexListGraph>(_ roads: G, _ name: String)
            where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
                let components = [
                    roads.connectedComponents(using: .dfs()).components.count, roads.connectedComponents(using: .unionFind()).components.count,
                ]
                let colors = [roads.coloring(using: .dsatur()).colorCount, roads.coloring(using: .welshPowell()).colorCount]
                #expect(!roads.exposesBothIncidences, "\(name)")
                #expect(components == [1, 1], "\(name)")
                #expect(colors == [2, 2], "\(name)")
                #expect(roads.isBipartite(), "\(name)")
            }

            for isReversed in [false, true] {
                var roads = AdjacencyList()
                let a = roads.addVertex()
                let b = roads.addVertex()
                roads.addEdge(from: isReversed ? b : a, to: isReversed ? a : b)
                let oneWay = roads.undirected().filterEdges { !$0.flipped }

                expectOneWayRoad(oneWay, "filtered")
                expectOneWayRoad(oneWay.filterVertices { _ in true }, "filtered twice")
                expectOneWayRoad(oneWay.memoized(), "memoized")
                expectOneWayRoad(oneWay.reversed(), "reversed")
                expectOneWayRoad(oneWay.withEdgeProperty(for: Toll.self) { _, _ in 0 }, "computed edge property")
                expectOneWayRoad(oneWay.withVertexProperty(for: StopNumber.self) { _, _ in 0 }, "computed vertex property")
                expectOneWayRoad(try #require(oneWay.bipartiteView()), "bipartite")
                try oneWay.withTaskCancellation { expectOneWayRoad($0, "cancellable") }
            }
        }
    #endif

    @Test func aOneWayRoundTripIsAnEulerianCycle() throws {
        var roads = AdjacencyList()
        let stops = (0 ..< 3).map { _ in roads.addVertex() }
        for i in stops.indices { roads.addEdge(from: stops[i], to: stops[(i + 1) % 3]) }
        let detourEdge = roads.addEdge(from: stops[0], to: stops[2])
        let detour = try #require(detourEdge)
        let oneWay = roads.undirected().filterEdges { !$0.flipped }

        #expect(oneWay.filterEdges { $0.base != detour }.eulerian.hasCycle())
        #expect(!oneWay.eulerian.hasCycle())
        #expect(oneWay.eulerian.hasPath())
    }

    @Test func filtersThatTreatBothIncidencesAlikeStayUndirected() throws {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        let c = roads.addVertex()
        roads.addEdge(from: a, to: b)
        roads.addEdge(from: a, to: a)
        let closedEdge = roads.addEdge(from: b, to: c)
        let closed = try #require(closedEdge)
        let trail = roads.undirected()

        #expect(trail.exposesBothIncidences)
        #expect(trail.filterVertices { $0 != c }.exposesBothIncidences)
        #expect(trail.filterEdges { $0.base != closed }.exposesBothIncidences)
        #expect(trail.filterEdges { _ in false }.exposesBothIncidences)
        // Only the closed road is one-way, and hiding its far end removes it from the view.
        let partlyOneWay = trail.filterEdges { $0.base != closed || !$0.flipped }
        #expect(!partlyOneWay.exposesBothIncidences)
        #expect(partlyOneWay.filterVertices { $0 != c }.exposesBothIncidences)
    }

    @Test func aClientGraphCanIdentifyBothIncidencesOfItsRoad() {
        struct Road: UndirectedIncidenceGraph, VertexListGraph {
            // false and true are the two stops. An incidence starts at its descriptor's stop.
            func vertices() -> [Bool] { [false, true] }
            var vertexCount: Int { 2 }
            func outgoingEdges(of vertex: Bool) -> [Bool] { [vertex] }
            func outDegree(of vertex: Bool) -> Int { 1 }
            func source(of edge: Bool) -> Bool? { edge }
            func destination(of edge: Bool) -> Bool? { !edge }
            func edgeIdentity(of edge: Bool) -> Int { 0 }
        }
        let cached = Road().memoized()
        #expect(cached.edgeIdentity(of: false) == cached.edgeIdentity(of: true))
        #expect(!cached.isCyclic())
    }
}
