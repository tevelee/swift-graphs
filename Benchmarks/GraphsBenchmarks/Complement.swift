import Benchmark
import Graphs

/// A directed path with the same constant-time lookup for every vertex provider.
private protocol PathLookup: VertexListGraph, EdgeLookupGraph
where VertexDescriptor == Int, EdgeDescriptor == SimpleEdge<Int> {}

extension PathLookup {
    func edge(from source: Int, to destination: Int) -> SimpleEdge<Int>? {
        source + 1 == destination ? .init(source: source, destination: destination) : nil
    }
}

private struct ArrayPath: PathLookup {
    let list: [Int]
    func vertices() -> [Int] { list }
}

private struct GeneratedPath<Vertices: Sequence<Int>>: PathLookup {
    let vertexCount: Int
    let list: () -> Vertices

    func vertices() -> Vertices { list() }
}

func registerComplementBenchmarks() {
    for size in [8, 128] {
        registerComplement("Array", size: size) {
            (ArrayPath(list: Array(0 ..< size)), 0, 2)
        }
        registerComplement("ArrayProvider", size: size) {
            let vertices = Array(0 ..< size)
            return (GeneratedPath(vertexCount: size) { vertices }, 0, 2)
        }
        registerComplement("Iterator", size: size) {
            let graph = GeneratedPath(vertexCount: size) { AnyIterator((0 ..< size).makeIterator()) }
            return (graph, 0, 2)
        }
        registerComplement("Matrix", size: size) {
            var graph = AdjacencyMatrix()
            let vertices = (0 ..< size).map { _ in graph.addVertex() }
            for index in 1 ..< size {
                graph.addEdge(from: vertices[index - 1], to: vertices[index])
            }
            return (graph, vertices[0], vertices[2])
        }
    }
}

private func registerComplement<G: VertexListGraph & EdgeLookupGraph>(
    _ name: String,
    size: Int,
    makePath: @escaping @Sendable () -> (G, G.VertexDescriptor, G.VertexDescriptor)
) where G.VertexDescriptor: Hashable {
    let path = "Complement/\(name)/\(size)"
    let batch = Benchmark.Configuration(scalingFactor: .kilo)
    Benchmark("\(path)/first", configuration: batch) { benchmark, fixture in
        let (graph, source, destination) = fixture
        let complement = graph.complement()
        var first: ComplementGraphView<G>.EdgeDescriptor?
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var edges = complement.edges().makeIterator()
            first = edges.next()
            blackHole(first)
        }
        benchmark.stopMeasurement()
        precondition(first == .init(source: source, destination: destination))
    } setup: {
        makePath()
    }

    let full = size == 8 ? batch : Benchmark.defaultConfiguration
    Benchmark("\(path)/all", configuration: full) { benchmark, fixture in
        let (graph, _, _) = fixture
        let complement = graph.complement()
        var count = 0
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            count = 0
            for edge in complement.edges() where edge.source != edge.destination {
                count += 1
            }
            blackHole(count)
        }
        benchmark.stopMeasurement()
        // Of n(n − 1) distinct ordered pairs, n − 1 are path edges.
        precondition(count == (size - 1) * (size - 1))
    } setup: {
        makePath()
    }
}
