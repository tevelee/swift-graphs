import Graphs
import Testing

@Test func rowsStartOneSearchPerRequest() throws {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    var seen: [Int] = []
    let bfs = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().observing(.vertexExamined) { seen.append($0) }
    let rows = graph.distanceRows(using: bfs)
    var it = rows.makeIterator()
    #expect(seen.isEmpty)
    let value = it.next()
    let first = try #require(value)
    #expect(first.source == 0 && first.distances[2] == 2)
    #expect(seen == [0, 1, 2])
    #expect(it.next()?.distances[2] == 1)
    #expect(first.distances[2] == 2)
    #expect(seen == [0, 1, 2, 1, 2])
    let paths = graph.shortestPathRows(using: bfs)
    #expect(paths.map(\.source) == [0, 1, 2])
    #expect(paths.first(where: { _ in true })?.path(to: 2, in: graph)?.vertices == [0, 1, 2])
}

private struct SinglePassVertices: IncidenceGraph, VertexListGraph {
    let vertexCount: Int

    var onList: () -> Void = {}

    func vertices() -> AnyIterator<Int> {
        onList()
        return AnyIterator((0 ..< vertexCount).makeIterator())
    }
    func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] { [] }
    func outDegree(of vertex: Int) -> Int { 0 }
    func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
    func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
}

@Test func rowsRestartWithSinglePassVertices() {
    for count in 0 ... 2 {
        var listings = 0
        let graph = SinglePassVertices(vertexCount: count) { listings += 1 }
        let distances = graph.distanceRows(using: .bfs())
        let paths = graph.shortestPathRows(using: .bfs())
        var first = distances.makeIterator()
        var second = distances.makeIterator()
        var a = paths.makeIterator()
        var b = paths.makeIterator()
        #expect(listings == 0)
        for source in 0 ..< count {
            #expect(first.next()?.source == source)
            #expect(second.next()?.source == source)
            #expect(a.next()?.source == source)
            #expect(b.next()?.source == source)
            #expect(listings == 4)
        }
        // Even an empty listing opens once on the first request.
        #expect(first.next() == nil)
        #expect(second.next() == nil)
        #expect(a.next() == nil)
        #expect(b.next() == nil)
        #expect(listings == 4)
        #expect(distances.map(\.source) == Array(0 ..< count))
        #expect(paths.map(\.source) == Array(0 ..< count))
        #expect(listings == 6)
    }
}

@Test func clientDefinedResultsStartOnlyOnDemand() {
    var starts = 0
    let results = AlgorithmResults<Int, Int> { observer in
        starts += 1
        var values = [1, 2].makeIterator()
        return AnyIterator {
            guard let next = values.next() else { return nil }
            observer?.receive(next)
            return next
        }
    }
    var seen: [Int] = []
    let first = results.observing { seen.append($0) }.makeIterator()
    #expect(starts == 0)
    #expect(first.next() == 1)
    #expect(Array(results) == [1, 2])
    #expect(starts == 2)
    #expect(seen == [1])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY || GRAPHS_ADVANCED
    @Test func listsVerticesOncePerGroupIterator() {
        var listings = 0
        let graph = SinglePassVertices(vertexCount: 2) { listings += 1 }
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(Array(graph.weakComponentSequence()) == [[0], [1]])
            #expect(listings == 1)
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            listings = 0
            #expect(Array(graph.maximalCliques()) == [[0], [1]])
            #expect(listings == 1)
        #endif
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    private final class SingleListingLine: IncidenceGraph, VertexListGraph, EdgeListGraph {
        let listing = AnyIterator([0, 1].makeIterator())
        let vertexCount = 2
        var listings = 0
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return listing
        }
        func edges() -> [Int] { [0] }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    @Test func bellmanFordSharesOneListingAcrossSources() {
        let graph = SingleListingLine()
        var examined: [Int] = []
        let sequence = graph.shortestPathRows(using: .bellmanFord(weight: .uniform(1)).observing(.vertexExamined) { examined.append($0) })
        #expect(graph.listings == 0)
        let paths = Array(sequence)
        #expect(graph.listings == 1)
        #expect(examined == [0, 1, 0, 1])
        #expect(paths.map(\.source) == [0, 1])
        #expect(paths.first?.hasNegativeCycle == false)
        #expect(paths.first?.distance(to: 1) == .finite(1))
        let rows = Array(SingleListingLine().distanceRows(using: .bellmanFord(weight: .uniform(1))))
        #expect(rows.map(\.source) == [0, 1])
        #expect(rows.first?.distances[1] == 1)
        let table = SingleListingLine().shortestPathsForAllPairs(using: .bellmanFord(weight: .uniform(1)).allPairs())
        #expect(table.distance(from: 0, to: 1) == .finite(1))
        #expect(table.distance(from: 1, to: 0) == .infinite)
    }

    @Test func distanceProjectionPreservesSharedSources() {
        let graph = SingleListingLine()
        let strategy = BellmanFordShortestPath<SingleListingLine, Int>(weight: .uniform(1))
        var examined: [Int] = []
        let projected = strategy.observing(.vertexExamined) { examined.append($0) }.distancesOnly().observing { _ in }
        let rows = Array(graph.distanceRows(using: projected))
        #expect(rows.map(\.source) == [0, 1])
        #expect(rows.first?.distances[1] == 1)
        #expect(graph.listings == 1)
        #expect(examined == [0, 1, 0, 1])
    }
#endif
