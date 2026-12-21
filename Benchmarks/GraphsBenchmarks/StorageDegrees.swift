import Benchmark
import Graphs

func registerStorageDegreeBenchmarks() {
    let size = 8_192
    @Sendable func coo() -> COOEdgeStorage<Int> {
        var store = COOEdgeStorage<Int>()
        for vertex in 0 ..< size {
            _ = store.addEdge(from: 0, to: vertex)
            _ = store.addEdge(from: vertex, to: 0)
        }
        return store
    }

    @Sendable func binary() -> BinaryEdgeStore<Int> {
        var store = BinaryEdgeStore<Int>()
        for vertex in 0 ..< size {
            store.addEdge(from: vertex, to: 0)
            store.addEdge(from: vertex, to: vertex)
        }
        return store
    }

    // Both stores include two loops at zero. Each measured direction has
    // degree size + 1 at zero and degree one at every other live vertex.
    func register<Store: Sendable>(
        _ name: String,
        setup: @escaping @Sendable () -> Store,
        degree: @escaping @Sendable (Store, Int) -> Int
    ) {
        for (row, first, pairTotal) in [("hub", 0, size + 2), ("sparse", 3, 2), ("absent", -3, 0)] {
            Benchmark("Storage/Degree/\(name)/\(row)") { benchmark, input in
                let (store, vertices) = input
                var total = 0
                benchmark.startMeasurement()
                for vertex in vertices { total += degree(store, vertex) }
                benchmark.stopMeasurement()
                precondition(total == 150 * pairTotal)
                blackHole(total)
            } setup: {
                (setup(), (0 ..< 300).map { first + $0 % 2 })
            }
        }
    }

    register("COO/out", setup: coo) { $0.outDegree(of: $1) }
    register("COO/in", setup: coo) { $0.inDegree(of: $1) }
    register("Binary/in", setup: binary) { $0.inDegree(of: $1) }
}
