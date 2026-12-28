import Graphs
import Testing

struct UndirectedMultiplicityTests {
    @Test func twoEqualRoadsCloseACycle() throws {
        let roads = InlineGraph(edges: [(0, 1), (0, 1)]).indexingIncomingEdges().undirected()
        #expect(roads.isCyclic(using: .unionFind()))
        #expect(roads.isCyclic())
        #expect(roads.eulerian.hasCycle())
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(roads.findCycle()?.vertices == [0, 1, 0])
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            let cycle = try #require(roads.eulerian.cycle())
            #expect(cycle.vertices == [0, 1, 0])
            #expect(cycle.edges.map(\.flipped) == [false, true])
        #endif
    }

    @Test func inducedRowsRetainEveryOccurrenceFromTheFirstEndpoint() {
        let roads = InlineGraph(edges: [(0, 1), (0, 1), (1, 1), (1, 1)]).indexingIncomingEdges().undirected()
        let region = roads.induced(by: [1, 0])
        #expect(region.edgeCount == 4)
        #expect(region.edges().map(\.flipped) == [false, false, true, true])
        #expect(!region.isTree())
        #expect(region.isCyclic(using: .unionFind()))
        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            #expect(region.eulerian.cycle()?.edges.count == 4)
        #endif
    }

    @Test func twoCopiesOfOneDirectionDoNotMakeAPair() {
        let roads = InlineGraph(edges: [(0, 1), (0, 1), (1, 1), (1, 1)]).indexingIncomingEdges().undirected()
        let oneWay = roads.memoized().filterEdges { !$0.flipped }
        #expect(!oneWay.exposesBothIncidences)
        #expect(!oneWay.induced(by: [0, 1]).exposesBothIncidences)
        #expect(!oneWay.induced(by: [1]).exposesBothIncidences)
        #expect(!oneWay.eulerian.hasCycle())
        #expect(oneWay.undirected().outDegree(of: 1) == 6)
    }

    @Test func removingTheLastSplitRestoresAllTheRemainingPairs() {
        let roads = InlineGraph(edges: [(0, 1), (0, 1), (1, 2)]).indexingIncomingEdges().undirected()
        let split = roads.filterEdges { $0.base.destination != 2 || !$0.flipped }
        #expect(!split.exposesBothIncidences)
        #expect(split.edgeCount == 5)
        let paired = split.memoized().filterVertices { $0 != 2 }
        #expect(paired.exposesBothIncidences)
        #expect(paired.edgeCount == 2)
        #expect(paired.edges().map(\.flipped) == [false, false])
    }

    private struct Links: BidirectionalGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        let links: [EdgeDescriptor]
        func edges() -> [EdgeDescriptor] { links }
        func source(of edge: EdgeDescriptor) -> Int? { edge.source }
        func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] { links.filter { $0.source == vertex } }
        func incomingEdges(of vertex: Int) -> [EdgeDescriptor] { links.filter { $0.destination == vertex } }
    }

    @Test func filteringWithoutAVertexListVisitsEachOrientationOncePerOccurrence() {
        let road = SimpleEdge(source: 0, destination: 1)
        let loop = SimpleEdge(source: 1, destination: 1)
        let links = Links(links: [road, road, loop, loop]).undirected().reversed()
        let paired = links.filterEdges { _ in true }
        #expect(paired.exposesBothIncidences)
        #expect(paired.edgeCount == 4)
        let backward = links.filterEdges { $0.flipped }
        #expect(!backward.exposesBothIncidences)
        #expect(backward.edges().map(\.base) == [road, road, loop, loop])
    }
}

extension UndirectedMultiplicityTests {
    /// An identity is a key for shared properties. Count each occurrence of
    /// that key separately when checking the two incidences of every road.
    private func checkRoads<G: UndirectedIncidenceGraph & VertexListGraph & EdgeListGraph>(
        _ roads: G,
        distinct: Int
    ) where G.EdgeDescriptor: Hashable {
        let listed = Array(roads.edges())
        let incidences = roads.vertices().flatMap { roads.outgoingEdges(of: $0) }
        let edgesByKey = Dictionary(grouping: listed, by: roads.edgeIdentity).mapValues(\.count)
        let rowsByKey = Dictionary(grouping: incidences, by: roads.edgeIdentity).mapValues(\.count)
        #expect(roads.edgeCount == 2)
        #expect(listed.count == 2)
        #expect(edgesByKey.count == distinct)
        #expect(rowsByKey == edgesByKey.mapValues { 2 * $0 })
        #expect(roads.edgeIndex().descriptors.count == distinct)
    }

    @Test func equalValuesShareAKeyButBothRoadsContributeIncidences() {
        let roads = InlineGraph(edges: [(0, 1), (0, 1)]).indexingIncomingEdges().undirected()
        // Existing clients can use the original edge value as a dictionary key.
        let keys: [SimpleEdge<Int>] = roads.edges().map(roads.edgeIdentity)
        #expect(keys == Array(repeating: SimpleEdge(source: 0, destination: 1), count: 2))
        checkRoads(roads, distinct: 1)
        checkRoads(roads.induced(by: [1, 0]), distinct: 1)
        checkRoads(roads.reversed().memoized().undirected(), distinct: 1)
    }

    @Test func separateDescriptorsKeepEqualTollsIndependent() {
        var network = KeyedGraph<Int, NoValue, Int>()
        network.addVertex(0)
        network.addVertex(1)
        network.addEdge(from: 0, to: 1, value: 5)
        network.addEdge(from: 0, to: 1, value: 5)
        let roads = network.undirected()
        let keys: [KeyedEdge<Int>] = roads.edges().map(roads.edgeIdentity)
        #expect(Set(keys).count == 2)
        checkRoads(roads, distinct: 2)
        checkRoads(roads.induced(by: [1, 0]), distinct: 2)
        checkRoads(roads.reversed().memoized().undirected(), distinct: 2)
    }
}
