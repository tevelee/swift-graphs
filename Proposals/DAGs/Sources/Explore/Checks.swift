import Graphs

func checkDAGs() {
    let ids = Array(0 ..< 4)
    let arcs = ids.flatMap { u in ids.filter { $0 != u }.map { v in (u, v) } }
    var accepted = 0
    for mask in 0 ..< 4096 {
        var g = WeightedGraph<Int, Int>(vertices: ids) {}
        var rows = Array(repeating: [(Int, Int)](), count: 4)
        for (i, (a, b)) in arcs.enumerated() where mask & (1 << i) != 0 {
            let cost = i % 5 - 2
            g.addEdge(from: a, to: b, value: cost)
            rows[a].append((b, cost))
        }
        var counts = Array(repeating: Array(repeating: 0, count: 4), count: 4)
        var maxima = Array(repeating: [Int: Int](), count: 4)
        var minima = Array(repeating: [Int: Int](), count: 4)
        var loop = false
        for s in ids {
            func enumerate(_ v: Int, _ seen: Set<Int>, _ total: Int) {
                if seen.contains(v) {
                    loop = true
                    return
                }
                counts[s][v] += 1
                minima[s][v] = min(total, minima[s][v, default: Int.max])
                maxima[s][v] = max(total, maxima[s][v, default: Int.min])
                for (w, weight) in rows[v] { enumerate(w, seen.union([v]), total + weight) }
            }
            enumerate(s, [], 0)
        }
        let result = g.acyclicView()
        precondition((result == nil) == loop)
        guard let dag = result else { continue }
        accepted += 1
        for v in ids {
            let forward = dag.pathCounts(from: v)
            precondition(dag.shortestDistances(from: v, weight: .value) == minima[v])
            let backward = dag.reversed().pathCounts(from: v)
            precondition(dag.longestDistances(from: v, weight: .value) == maxima[v])
            for w in ids {
                precondition(forward[w] == counts[v][w] && backward[w] == counts[w][v])
            }
        }
        let sub = dag.filterVertices { $0 != 0 }
        for v in 1 ... 3 {
            let restricted = sub.reversed().pathCounts(from: v)
            for w in 1 ... 3 {
                precondition(restricted[w] == counts[w][v] - counts[w][0] * counts[0][v])
            }
        }
    }
    precondition(accepted == 543)
    print("Validated 4,096 directed graphs, including", accepted, "DAGs")
}

func checkBoundaries() {
    let graph = WeightedGraph<Int, Int>(vertices: [3]) {
        (0, 1, -2)
        (0, 1, -3)
        (1, 2, -1)
    }
    let dag = graph.acyclicView()!
    precondition(dag.pathCounts(from: 0)[2] == 2 && dag.longestDistances(from: 0, weight: .value)[2] == -3)
    precondition(dag.shortestDistances(from: 0, weight: .value)[2] == -4)
    precondition(dag.pathCounts(from: 0)[3] == 0 && dag.longestDistances(from: 0, weight: .value)[3] == nil)
    let cyclic = InlineGraph(edges: [(0, 1), (1, 2), (0, 3), (3, 3)])
    precondition(cyclic.acyclicView() == nil && cyclic.pathCount(from: 0, to: 2) == 1)
    precondition(cyclic.filterVertices { $0 != 3 }.acyclicView()!.pathCounts(from: 0)[2] == 1)
    let empty = WeightedGraph<Int, Int>()
    precondition(empty.acyclicView()?.topologicalOrder.isEmpty == true)
    print("Verified signed costs, parallel edges, an empty graph, an isolate and an irrelevant cycle")
}
