import Benchmark
import Graphs

func registerKeyedLookupBenchmarks() {
    // Hold query count fixed. Each destination has just one incoming edge.
    for width in [8, 256, 4_096] {
        var graph = KeyedGraph<Int, Void, Int>()
        for vertex in 0 ... width { graph[vertex] = () }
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
}
