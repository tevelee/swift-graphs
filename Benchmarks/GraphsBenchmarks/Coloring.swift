import Benchmark
import Graphs

func registerColoringBenchmarks() {
    Benchmark("Coloring/Greedy/undirected-2k-d12") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 12)
        let algorithm: GreedyColoringAlgorithm<BenchGraph, Int> = .greedy()
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.colorGraph(using: algorithm)
            blackHole(result)
        }
    }

    Benchmark("Coloring/DSatur/undirected-2k-d12") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 12)
        let algorithm: DSaturColoringAlgorithm<BenchGraph, Int> = .dsatur()
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.colorGraph(using: algorithm)
            blackHole(result)
        }
    }

    // Each assignment adds a new unavailable color to every uncolored vertex.
    for indexed in [false, true] {
        let output = indexed ? "indexed" : "result"
        Benchmark("Coloring/DSatur/clique-160/\(output)") { benchmark in
            var graph = WeightedGraph<Int, Int>()
            for i in 0 ..< 160 { graph[i] = () }
            for i in 0 ..< 160 {
                for j in (i + 1) ..< 160 { graph.addEdge(from: i, to: j, value: 1) }
            }
            var colors = IndexedPropertyMap<Int, Int?>(count: 160, repeating: nil)
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                if indexed {
                    blackHole(graph.colorGraph(storingIn: &colors, using: .dsatur()))
                } else {
                    blackHole(graph.colorGraph(using: .dsatur()))
                }
            }
            benchmark.stopMeasurement()
            blackHole(colors)
        }
    }

    Benchmark("Coloring/WelshPowell/undirected-2k-d12") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 12)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.colorGraph(using: .welshPowell()))
        }
    }

    // Each class accepts one vertex. A single arc per pair suffices for a conflict.
    Benchmark("Coloring/WelshPowell/clique-180") { benchmark in
        var graph = BenchGraph()
        let vertices = (0 ..< 180).map { _ in graph.addVertex() }
        for i in vertices.indices {
            for j in (i + 1) ..< vertices.count {
                graph.addEdge(from: vertices[i], to: vertices[j])
            }
        }
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.colorGraph(using: .welshPowell()))
        }
    }

    // In path order, each removal updates at most one remaining neighbor.
    for size in [1, 2, 4_096] {
        Benchmark("Coloring/SmallestLast/pathSize=\(size)") { benchmark in
            var graph = AdjacencyList()
            let vertices = (0 ..< 4_096).map { _ in graph.addVertex() }
            for index in vertices.indices where index % size != 0 {
                graph.addEdge(from: vertices[index - 1], to: vertices[index])
            }
            benchmark.startMeasurement()
            let order = graph.orderVertices(using: .smallestLastVertex())
            benchmark.stopMeasurement()
            precondition(order.orderedVertices.elementsEqual(vertices.reversed()))
            blackHole(order)
        }
    }

    Benchmark("Coloring/SmallestLast/undirected-2k-d12") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 12)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.orderVertices(using: .smallestLastVertex()))
        }
    }

    Benchmark("Coloring/Sequential/undirected-2k-d12") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 12)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex())))
        }
    }

    // Vary the number of minimum-degree searches at a fixed vertex count.
    for size in [1, 2, 16, 8_192] {
        Benchmark("Ordering/ReverseCuthillMcKee/pathSize=\(size)") { benchmark in
            var graph = AdjacencyList()
            let vertices = (0 ..< 8_192).map { _ in graph.addVertex() }
            for index in vertices.indices where index % size != 0 {
                graph.addEdge(from: vertices[index - 1], to: vertices[index])
            }
            benchmark.startMeasurement()
            let order = graph.orderVertices(using: .reverseCuthillMcKee())
            benchmark.stopMeasurement()
            precondition(order.orderedVertices.elementsEqual(vertices.reversed()))
            blackHole(order)
        }
    }

    Benchmark("Coloring/SequentialRCM/undirected-2k-d12") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 12)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.colorGraph(using: .sequential(orderUsing: .reverseCuthillMcKee())))
        }
    }
}
