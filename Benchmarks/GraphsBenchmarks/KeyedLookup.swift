import Benchmark
import Graphs

func registerKeyedLookupBenchmarks() {
    // Hold query count fixed. Each destination has just one incoming edge.
    for width in [8, 256, 4_096] {
        var graph = KeyedGraph<Int, NoValue, Int>()
        for vertex in 0 ... width { graph.addVertex(vertex) }
        for destination in 1 ... width { graph.addEdge(from: 0, to: destination, value: destination) }
        let hub = graph
        let destinations = (0 ..< 8_192).map { 1 + $0 % width }
        let first = Array(repeating: 1, count: destinations.count)
        let name = "KeyedLookup/width-\(width)"
        Benchmark("\(name)/first") { _ in
            for destination in first { blackHole(hub.edge(from: 0, to: destination)) }
        }
        Benchmark("\(name)/varying") { _ in
            for destination in destinations { blackHole(hub.edge(from: 0, to: destination)) }
        }
        Benchmark("\(name)/all") { _ in
            for destination in destinations { blackHole(hub.edges(from: 0, to: destination)) }
        }
    }

    // An early outgoing match can be the last edge in a shorter incoming row.
    var graph = KeyedGraph<Int, NoValue, Int>()
    for vertex in 0 ... 3 { graph.addVertex(vertex) }
    for i in 0 ..< 4_080 { graph.addEdge(from: 2, to: 1, value: i) }
    for i in 0 ..< 8 { graph.addEdge(from: 0, to: 3, value: i) }
    graph.addEdge(from: 0, to: 1, value: 0)
    for i in 9 ..< 4_096 { graph.addEdge(from: 0, to: 3, value: i) }
    let skewed = graph
    Benchmark("KeyedLookup/width-4096/olderIncoming") { _ in
        for _ in 0 ..< 8_192 { blackHole(skewed.edge(from: 0, to: 1)) }
    }
}
