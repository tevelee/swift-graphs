import Dispatch

// Reuse the same descriptors across six concrete graph types. Each view
// owns its rows. Only the compiled cache operations can be shared.
private enum Departures: VertexProperty { static let defaultValue = 0 }
private enum Fee: EdgeProperty { static let defaultValue = 0 }

// Keep construction inside the loop, even when every query uses the same vertex.
@inline(never)
private func freshCache<G: IncidenceGraph>(_ view: G) -> MemoizedGraph<G> where G.VertexDescriptor: Hashable {
    view.memoized()
}

private func measureMemoizedViews() {
    let count = 64
    let degree = 4
    var graph = WeightedGraph<Int, UInt>(vertices: Array(0 ..< count)) {}
    for vertex in 0 ..< count {
        for offset in 1 ... degree {
            graph.addEdge(from: vertex, to: (vertex + offset) % count, value: UInt(offset))
        }
    }

    var queries: [(String, Int, () -> Int)] = []
    func add<G: BidirectionalGraph>(_ view: G, name: String)
    where G.VertexDescriptor == Int, G.EdgeDescriptor == KeyedEdge<Int> {
        let repetitions = 512
        queries.append(
            (
                "\(name)-first", repetitions * degree,
                {
                    var sum = 0
                    for _ in 0 ..< repetitions {
                        sum += freshCache(view).outDegree(of: 0)
                    }
                    return sum
                }
            )
        )
        let bounded = view.memoized(capacity: count / 4)
        let warm = view.memoized()
        for vertex in 0 ..< count {
            precondition(warm.outDegree(of: vertex) == degree && warm.inDegree(of: vertex) == degree)
        }
        let total = 2 * count * degree
        queries.append(
            (
                "\(name)-evict", total,
                {
                    var sum = 0
                    for vertex in 0 ..< count {
                        sum += bounded.outDegree(of: vertex) + bounded.inDegree(of: vertex)
                    }
                    return sum
                }
            )
        )
        queries.append(
            (
                "\(name)-warm", total * 16,
                {
                    var sum = 0
                    for index in 0 ..< count * 16 {
                        let vertex = index % count
                        sum += warm.outDegree(of: vertex) + warm.inDegree(of: vertex)
                    }
                    return sum
                }
            )
        )
        queries.append(
            (
                "\(name)-refill", total,
                {
                    warm.invalidate()
                    var sum = 0
                    for vertex in 0 ..< count {
                        sum += warm.outDegree(of: vertex) + warm.inDegree(of: vertex)
                    }
                    return sum
                }
            )
        )
    }

    add(graph, name: "base")
    add(graph.reversed(), name: "reverse")
    add(graph.filterVertices { $0 >= 0 }, name: "filter")
    add(graph.induced(by: 0 ..< count), name: "induced")
    add(graph.orderingOutgoingEdges { graph[$0] < graph[$1] }, name: "ordered")
    let computed = graph.withEdgeProperty(for: Fee.self) { edge, base in Int(base[edge]) }
    let counts = graph.withVertexProperty(for: Departures.self) { vertex, base in base.outDegree(of: vertex) }
    precondition(counts[0][Departures.self] == degree)
    precondition(computed[graph.edge(from: 0, to: 1)!][Fee.self] == 1)
    add(computed, name: "computed")
    for round in 0 ... 9 {
        for index in queries.indices {
            let (name, expected, query) = queries[(round + index) % queries.count]
            let start = DispatchTime.now().uptimeNanoseconds
            let result = query()
            let elapsed = DispatchTime.now().uptimeNanoseconds - start
            precondition(result == expected, name)
            if round > 0 { print(name, elapsed) }
        }
    }
}

if CommandLine.arguments.contains("--time-views") { measureMemoizedViews() }
