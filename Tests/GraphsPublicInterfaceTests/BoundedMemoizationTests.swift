import Graphs
import Testing

@Test func evictsWholeVerticesAndSharesInvalidation() {
    var reads: [Int] = []
    let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
        reads.append(v)
        return [v + 1]
    }.memoized(capacity: 2)
    let copy = graph
    for v in [1, 2, 1, 3, 2] { _ = graph.outDegree(of: v) }
    #expect(reads == [1, 2, 3, 2])
    copy.invalidate()
    #expect(graph.outDegree(of: 2) == 1 && reads.count == 5)
    let uncached = graph.base.memoized(capacity: 0)
    _ = uncached.outDegree(of: 1)
    _ = uncached.outDegree(of: 1)
    #expect(reads.count == 7)
}
