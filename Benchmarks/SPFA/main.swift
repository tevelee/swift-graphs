// Run this macOS client against a release build as described in Benchmarks/README.md.
import Darwin
import Dispatch
import Graphs

// The graph stores no arrays. Only the reachable prefix has edges.
struct Line: IncidenceGraph, VertexListGraph {
    let count: Int
    let reached: Int

    func vertices() -> Range<Int> { 0 ..< count }
    func outgoingEdges(of vertex: Int) -> Range<Int> {
        vertex ..< (vertex + 1 < reached ? vertex + 1 : vertex)
    }
    func source(of edge: Int) -> Int? { edge }
    func destination(of edge: Int) -> Int? { edge + 1 }

    func check(_ row: SingleSourceShortestPaths<Int, Int, Int>) {
        precondition(row.isComplete && !row.hasNegativeCycle)
        precondition(row.distances.count == count && row.predecessors.count == reached - 1)
        for vertex in vertices() {
            let expected: Cost<Int> = vertex < reached ? .finite(vertex) : .infinite
            precondition(row.distances[vertex] == expected)
            if vertex > 0 && vertex < reached {
                precondition(row.predecessors[vertex, default: nil] == vertex - 1)
            }
        }
    }
}

func liveBytes() -> Int {
    var statistics = malloc_statistics_t()
    malloc_zone_statistics(nil, &statistics)
    return Int(statistics.size_in_use)
}

@inline(never)
func heapSample(_ graph: Line) -> (first: Int, last: Int, retained: Int) {
    var first = 0
    var last = 0
    var visits = 0
    let strategy = SPFAShortestPath<Line, Int>(weight: .uniform(1)).observing(.vertexExamined) { vertex in
        precondition(vertex == visits)
        visits += 1
        if vertex == 0 { first = liveBytes() }
        if vertex == graph.reached - 1 { last = liveBytes() }
    }
    let before = liveBytes()
    let row = graph.shortestPaths(from: 0, using: strategy)
    let after = liveBytes()
    precondition(visits == graph.reached)
    graph.check(row)
    return (first - before, last - before, after - before)
}

// Keep observer callbacks and allocator sampling out of the timed search.
@inline(never)
func elapsed(_ graph: Line) -> UInt64 {
    let start = DispatchTime.now().uptimeNanoseconds
    let row = graph.shortestPaths(from: 0, using: .spfa(weight: .uniform(1)))
    let duration = DispatchTime.now().uptimeNanoseconds - start
    graph.check(row)
    return duration
}

print("vertices,reached,first_bytes,last_bytes,retained_bytes,search_ns")
for reached in [1, 32, 1_024, 4_096, 4_097, 262_144] {
    let graph = Line(count: 262_144, reached: reached)
    _ = heapSample(graph)
    _ = elapsed(graph)
    for _ in 0 ..< 9 {
        let bytes = heapSample(graph)
        let duration = elapsed(graph)
        print("\(graph.count),\(reached),\(bytes.first),\(bytes.last),\(bytes.retained),\(duration)")
    }
}
