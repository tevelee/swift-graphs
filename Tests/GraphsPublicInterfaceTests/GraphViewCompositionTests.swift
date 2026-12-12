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
        #expect(!named.hasEulerianCycle())

        roads.addEdge(from: a, to: b)
        #expect(roads.undirected().memoized().isCyclic())
        #expect(roads.undirected().memoized().hasEulerianCycle())
    }

    @Test func loopsAndReciprocalEdgesKeepTheirStoredIdentity() {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        roads.addEdge(from: a, to: a)
        #expect(roads.undirected().memoized().hasEulerianCycle())
        roads.addEdge(from: a, to: b)
        roads.addEdge(from: b, to: a)
        let trail = roads.undirected().memoized()
        #expect(trail.edgeCount == 3)
        #expect(trail.hasEulerianCycle())
        #expect(trail.isCyclic())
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
