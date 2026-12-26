import Dispatch

// Keep construction and answer checks outside the timed interval. Each sample
// starts with a new cache for cold rows and a populated cache for warm rows.
func measureViews() {
    let width = 128
    let rowCount = 128
    var graph = WeightedGraph<Int, UInt>()
    for vertex in 0 ..< rowCount + width { graph.addVertex(vertex) }
    for source in 0 ..< rowCount {
        for offset in 0 ..< width {
            graph.addEdge(from: source, to: rowCount + offset, value: UInt(offset))
        }
        graph.addEdge(from: source, to: rowCount, value: 999)
    }
    let visible = graph.filterVertices { $0.isMultiple(of: 2) || $0 < rowCount }
    let selected = visible.induced(by: 0 ..< rowCount + width)
    let reversed = visible.reversed()
    let memoized = visible.memoized()
    let paired = graph.undirected().filterVertices { $0.isMultiple(of: 2) }
    let sources = 0 ..< rowCount
    let destinations = rowCount ..< rowCount + width
    let count = rowCount * (width / 2 + 1)
    let last = rowCount + width - 2
    for source in sources {
        precondition(memoized.edge(from: source, to: last) != nil)
    }

    let queries: [(String, Int, () -> Int)] = [
        ("outgoing", count, { sources.reduce(0) { $0 + visible.outDegree(of: $1) } }),
        ("incoming", count, { destinations.reduce(0) { $0 + visible.inDegree(of: $1) } }),
        ("reversed", count, { destinations.reduce(0) { $0 + reversed.outDegree(of: $1) } }),
        ("induced", count, { sources.reduce(0) { $0 + selected.outDegree(of: $1) } }),
        ("undirected", count, { (0 ..< rowCount + width).reduce(0) { $0 + paired.outDegree(of: $1) } }),
        (
            "cachedOutgoing", count,
            {
                let cold = visible.memoized()
                return sources.reduce(0) { $0 + cold.outDegree(of: $1) }
            }
        ),
        (
            "cachedIncoming", count,
            {
                let cold = visible.memoized()
                return destinations.reduce(0) { $0 + cold.inDegree(of: $1) }
            }
        ),
        (
            "first", 0,
            {
                let cold = visible.memoized()
                return sources.reduce(0) { $0 + Int(graph[cold.edge(from: $1, to: rowCount)!]) }
            }
        ),
        (
            "last", rowCount * (width - 2),
            {
                let cold = visible.memoized()
                return sources.reduce(0) { $0 + Int(graph[cold.edge(from: $1, to: last)!]) }
            }
        ),
        (
            "missing", rowCount,
            {
                let cold = visible.memoized()
                return sources.reduce(0) { $0 + (cold.edge(from: $1, to: 0) == nil ? 1 : 0) }
            }
        ),
        (
            "warm", rowCount * (width - 2),
            {
                sources.reduce(0) { $0 + Int(graph[memoized.edge(from: $1, to: last)!]) }
            }
        ),
    ]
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

if CommandLine.arguments.contains("--time-views") { measureViews() }
