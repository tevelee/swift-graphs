import Benchmark
import Graphs

func registerConnectivityBenchmarks() {
    Benchmark("Connectivity/Dominators/wide-1024-d256") { benchmark in
        let graph = WideDominatorGraph()
        let entry = WideDominatorGraph.Vertex(index: 0)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.dominatorTree(from: entry))
        }
    }

    // MARK: Connected components (DFS-based)

    Benchmark("Connectivity/ConnectedComponents/undirected-10k-d8") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.connectedComponents(using: .dfs())
            blackHole(result)
        }
    }

    // MARK: Strongly connected components

    Benchmark("Connectivity/SCC/Kosaraju/sparse-10k-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.stronglyConnectedComponents(using: .kosaraju())
            blackHole(result)
        }
    }

    Benchmark("Connectivity/SCC/Tarjan/sparse-10k-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.stronglyConnectedComponents(using: .tarjan())
            blackHole(result)
        }
    }

    // MARK: Partition membership index

    for groupCount in [1, 100, 10_000] {
        Benchmark("Connectivity/Partition/10k/groups-\(groupCount)") { (benchmark: Benchmark, groups: [[Int]]) in
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                blackHole(VertexPartition(groups: groups))
            }
            benchmark.stopMeasurement()
        } setup: {
            let width = 10_000 / groupCount
            let groups = (0 ..< groupCount).map { group in
                let start = group * width
                return Array(start ..< start + width)
            }
            let partition = VertexPartition(groups: groups)
            precondition(partition.vertexToGroup.count == 10_000)
            precondition((0 ..< 10_000).allSatisfy { partition.groupIndex(for: $0) == $0 / width })
            return groups
        }
    }

    // MARK: Articulation points

    Benchmark("Connectivity/ArticulationPoints/undirected-5k-d8") { benchmark in
        let (graph, _) = makeUndirectedSparseGraph(n: 5_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.articulationPoints(using: .tarjan())
            blackHole(result)
        }
    }

    for (name, target) in [("ring", 0), ("triangle", 9_997), ("path", -1)] {
        Benchmark("Connectivity/FindCycle/\(name)-10k") { benchmark in
            var arcs = (1 ..< 10_000).map { ($0 - 1, $0) }
            if target >= 0 { arcs.append((9_999, target)) }
            let graph = InlineGraph(edges: arcs)
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                blackHole(graph.findCycle())
            }
        }
    }

    Benchmark("Connectivity/EulerianCycle/ring-10k") { benchmark in
        var graph = BenchGraph()
        let vertices = (0 ..< 10_000).map { _ in graph.addVertex() }
        for i in vertices.indices {
            graph.addEdge(from: vertices[i], to: vertices[(i + 1) % vertices.count])
        }
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.eulerian.hasCycle())
        }
    }
}

// Generate each row on demand so the stored input does not dominate peak memory.
// Every vertex leads to the next 256 vertices around a ring of 1,024.
private struct WideDominatorGraph: IncidenceGraph {
    struct Vertex: Hashable {
        let index: Int
        let payload = SIMD16<UInt64>(repeating: 1)

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs.index == rhs.index }
        func hash(into hasher: inout Hasher) { hasher.combine(index) }
    }

    typealias VertexDescriptor = Vertex
    typealias EdgeDescriptor = Int

    func outgoingEdges(of vertex: Vertex) -> Range<Int> {
        let start = vertex.index * 256
        return start ..< (start + 256)
    }

    func source(of edge: Int) -> Vertex? { Vertex(index: edge / 256) }
    func destination(of edge: Int) -> Vertex? { Vertex(index: (edge / 256 + edge % 256 + 1) % 1024) }
}
