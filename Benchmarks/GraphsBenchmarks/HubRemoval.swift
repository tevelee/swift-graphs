import Benchmark
import Graphs

func registerHubRemovalBenchmarks() {
    // The boundary cases vary the incident count and surviving fraction independently.
    for (incident, survivors) in [(8, 2_048), (511, 511), (512, 512), (512, 513), (2_048, 0), (2_048, 2_048)] {
        for parallel in [false, true] {
            let shape = parallel ? "parallel" : "star"
            Benchmark("Storage/Hub/\(shape)/incident-\(incident)-survive-\(survivors)") { benchmark in
                var graph = AdjacencyList()
                let hub = graph.addVertex()
                let neighbors = (0 ..< (parallel ? 1 : incident)).map { _ in graph.addVertex() }
                for index in 0 ..< incident {
                    let neighbor = neighbors[parallel ? 0 : index]
                    if index.isMultiple(of: 2) {
                        graph.addEdge(from: hub, to: neighbor)
                    } else {
                        graph.addEdge(from: neighbor, to: hub)
                    }
                }

                // Keep the surviving suffix spread across distinct incidence rows.
                let path = (0 ... survivors).map { _ in graph.addVertex() }
                let kept = zip(path, path.dropFirst()).map { graph.addEdge(from: $0, to: $1)! }
                benchmark.startMeasurement()
                graph.remove(vertex: hub)
                benchmark.stopMeasurement()

                precondition(graph.vertexCount == neighbors.count + path.count)
                precondition(graph.edges().elementsEqual(kept))
                for neighbor in neighbors {
                    precondition(graph.inDegree(of: neighbor) == 0 && graph.outDegree(of: neighbor) == 0)
                }
                for (index, edge) in kept.enumerated() {
                    precondition(graph.outgoingEdges(of: path[index]).elementsEqual([edge]))
                    precondition(graph.incomingEdges(of: path[index + 1]).elementsEqual([edge]))
                }
                blackHole(graph)
            }
        }
    }

    Benchmark("Storage/Hub/bipartite-move/incident-2048") { benchmark in
        var graph = BipartiteAdjacencyList()
        let hub = graph.addVertex(to: .left)
        let neighbor = graph.addVertex(to: .right)
        for _ in 0 ..< 2_048 { graph.addEdge(from: hub, to: neighbor) }
        benchmark.startMeasurement()
        graph.move(vertex: hub, to: .right)
        benchmark.stopMeasurement()
        precondition(graph.vertexCount == 2 && graph.edgeCount == 0)
        precondition(graph.partition(of: hub) == .right)
        blackHole(graph)
    }
}
