import Graphs
import Testing

struct RepeatedUndirectedTests {
    private typealias Roads = WeightedGraph<Int, Int>

    @Test func aSingleRoadCannotBecomeACycle() throws {
        let roads = Roads { (0, 1, 7) }.undirected()
        func check<G: BidirectionalGraph & EdgeListGraph & VertexListGraph>(_ graph: G) throws
        where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
            let view = graph.undirected()
            #expect(view.edgeCount == 1)
            #expect(view.outDegree(of: 0) == 1)
            #expect(view.inDegree(of: 1) == 1)
            #expect(!view.isCyclic())
            let edge = try #require(view.outgoingEdges(of: 0).first { _ in true })
            let back = try #require(view.outgoingEdges(of: 1).first { _ in true })
            #expect(view.edgeIdentity(of: edge) == view.edgeIdentity(of: back))
            #expect(Array(view.incomingEdges(of: 0)) == [back])
            #expect(Array(view.incomingEdges(of: 1)) == [edge])
            #expect(Array(view.retainingEdges([back]).outgoingEdges(of: 0)) == [edge])
        }
        try check(roads)
        try check(roads.reversed().memoized())
        try check(roads.undirected())
    }

    @Test func reverseFirstEdgeWrappingPreservesTheSuppliedDescriptor() throws {
        let roads = Roads { (0, 1, 7) }.undirected()
        let reverse = try #require(roads.outgoingEdges(of: 1).first { _ in true })
        #expect(reverse.flipped)

        func check<G: BidirectionalGraph & EdgeListGraph>(_ base: G, paired: Bool) throws
        where G.VertexDescriptor == Int, G.EdgeDescriptor == UndirectedGraphView<Roads>.EdgeDescriptor {
            typealias View = UndirectedGraphView<G>
            let graph = View(base: base)
            let raw = View.EdgeDescriptor(base: reverse, flipped: false)
            #expect(Array(View.Edges(baseEdges: base.edges())) == [raw])
            var iterator = View.Edges.Iterator(baseIterator: base.edges().makeIterator())
            #expect(iterator.next() == raw)
            #expect(iterator.next() == nil)

            let edge = try #require(graph.edges().first { _ in true })
            #expect(Array(graph.outgoingEdges(of: 1)) == [edge])
            #expect(Array(graph.incomingEdges(of: 0)) == [edge])
            #expect(graph.source(of: edge) == graph.source(of: raw))
            #expect(graph.destination(of: edge) == graph.destination(of: raw))
            #expect(edge.flipped == paired)
            #expect(edge.base.flipped != paired)
        }

        try check(roads.induced(by: [1, 0]), paired: true)
        try check(roads.filterEdges { $0.flipped }, paired: false)
    }

    @Test func parallelRoadsLoopsAndReversedRepresentativesStayDistinct() {
        let roads = Roads {
            (0, 1, 5)
            (0, 1, 6)
            (1, 0, 7)
            (1, 1, 8)
        }.undirected().induced(by: [1, 0]).undirected()
        let edges = Array(roads.edges())
        #expect(edges.count == 4)
        #expect(roads.outgoingEdges(of: 0).map { roads[$0] }.sorted() == [5, 6, 7])
        #expect(roads.outgoingEdges(of: 1).map { roads[$0] }.sorted() == [5, 6, 7, 8, 8])
        let rows = roads.vertices().flatMap { roads.outgoingEdges(of: $0) }
        let counts = Dictionary(grouping: rows, by: roads.edgeIdentity)
        #expect(counts.count == 4)
        for edge in edges {
            #expect(rows.contains(edge))
            #expect(counts[roads.edgeIdentity(of: edge)]?.count == 2)
        }
    }

    @Test func walkingAllRowsDoesNotRecheckEveryPairAtEachVertex() {
        var roads = Roads()
        let count = 32
        for vertex in 0 ... count { roads[vertex] = () }
        for vertex in 1 ... count { roads.addEdge(from: 0, to: vertex, value: vertex) }
        var checks = 0
        let view = roads.undirected().filterEdges { _ in
            checks += 1
            return true
        }.undirected()
        let incidences = view.vertices().reduce(0) { $0 + Array(view.outgoingEdges(of: $1)).count }
        #expect(incidences == 2 * count)
        #expect(checks <= 4 * count)
    }

    @Test func allOrientationsOfParallelReciprocalAndLoopEdges() {
        let pairs = [(0, 1), (0, 1), (1, 0), (1, 1)]
        var roads = Roads()
        roads[0] = ()
        roads[1] = ()
        for (index, pair) in pairs.enumerated() {
            roads.addEdge(from: pair.0, to: pair.1, value: index)
        }
        let base = roads.undirected()
        for mask in 0 ..< 256 {
            // Two bits per stored edge. Any split makes all remaining arcs directed.
            let bits = pairs.indices.map { (mask >> (2 * $0)) & 3 }
            let paired = bits.allSatisfy { $0 == 0 || $0 == 3 }
            let expected = pairs.indices.flatMap { index in
                Array(repeating: index, count: paired ? bits[index] / 3 : bits[index].nonzeroBitCount)
            }
            let view = base.filterEdges { edge in
                bits[base[edge]] & (edge.flipped ? 2 : 1) != 0
            }.undirected()
            #expect(view.edges().map { view[$0] }.sorted() == expected, "mask \(mask)")
            for vertex in [0, 1] {
                let row = expected.flatMap { index in
                    [pairs[index].0, pairs[index].1].filter { $0 == vertex }.map { _ in index }
                }
                #expect(view.outgoingEdges(of: vertex).map { view[$0] }.sorted() == row, "mask \(mask)")
                #expect(view.incomingEdges(of: vertex).map { view[$0] }.sorted() == row, "mask \(mask)")
            }
        }
    }
}
