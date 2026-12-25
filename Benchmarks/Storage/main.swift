// Run this macOS client against a release build as described in Benchmarks/README.md.
import Darwin
import Dispatch
import Graphs

func liveBytes() -> Int {
    var statistics = malloc_statistics_t()
    malloc_zone_statistics(nil, &statistics)
    return Int(statistics.size_in_use)
}

func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

enum Shape: String, CaseIterable {
    case regular, layered
}

// Return only the graph so the temporary descriptor array is gone at the heap sample.
@inline(never)
func build(_ shape: Shape, count: Int) -> AdjacencyList {
    var graph = AdjacencyList()
    let vertices = (0 ..< count).map { _ in graph.addVertex() }
    let sources = shape == .regular ? count : count / 2
    let offset = count - sources
    for source in 0 ..< sources {
        for step in 1 ... (4 * count / sources) {
            let destination = offset + (source + step) % sources
            graph.addEdge(from: vertices[source], to: vertices[destination])
        }
    }
    return graph
}

@inline(never)
func measure(_ shape: Shape, count: Int) -> [Int] {
    let empty = liveBytes()
    let start = now()
    var graph = build(shape, count: count)
    let built = now()
    let bytes = liveBytes() - empty
    precondition(graph.vertexCount == count && graph.edgeCount == 4 * count)
    let vertices = graph.vertices().map { $0 }
    let first = vertices[0]
    let scan = now()
    var sum = 0
    for vertex in vertices {
        sum += graph.inDegree(of: vertex) + graph.outDegree(of: vertex)
    }
    let scanned = now()
    precondition(sum == 8 * count)

    // The undirected view reaches both partitions, including vertices with only incoming edges.
    var visited = 0
    let search = now()
    for _ in BreadthFirstSearchVisits(on: graph.undirected(), from: first) { visited += 1 }
    let searched = now()
    precondition(visited == count)

    let beforeCopy = liveBytes()
    let snapshot = graph
    let loop = graph.addEdge(from: first, to: first)!
    let copyBytes = liveBytes() - beforeCopy
    precondition(snapshot.edgeCount == 4 * count && snapshot.source(of: loop) == nil)
    graph.remove(edge: loop)

    // Removing live vertices also updates the global edge table and clears properties.
    let remove = now()
    for i in 0 ..< 16 { graph.remove(vertex: vertices[i * 257]) }
    let removed = now()
    precondition(graph.vertexCount == count - 16 && graph.edgeCount == 4 * count - 128)
    withExtendedLifetime(graph) {}
    return [bytes, copyBytes, Int(built - start), Int(scanned - scan), Int(searched - search), Int(removed - remove)]
}

for shape in Shape.allCases {
    _ = measure(shape, count: 10_000)
    for _ in 0 ..< 9 {
        let sample = measure(shape, count: 10_000)
        print(([shape.rawValue] + sample.map(String.init)).joined(separator: ","))
    }
}
