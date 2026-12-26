import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // Enumerate the input arcs directly. No topological ordering or graph traversal
    // is involved in deriving the expected labels and optimal route counts.
    @Test func orderedDAGPassesAgreeWithEveryFourVertexGraph() {
        let ids = Array(0 ..< 4)
        let arcs = ids.flatMap { u in ids.filter { $0 != u }.map { v in (u, v) } }
        var accepted = 0
        for mask in 0 ..< 4096 {
            var graph = WeightedGraph<Int, Int>(vertices: ids) {}
            var rows = Array(repeating: [(Int, Int)](), count: 4)
            for (i, (a, b)) in arcs.enumerated() where mask & (1 << i) != 0 {
                let cost = i % 5 - 2
                graph.addEdge(from: a, to: b, value: cost)
                rows[a].append((b, cost))
            }
            var counts = Array(repeating: Array(repeating: 0, count: 4), count: 4)
            var optimal = counts
            var maxima = Array(repeating: [Int: Int](), count: 4)
            var minima = Array(repeating: [Int: Int](), count: 4)
            var cycle = false
            for source in ids {
                func enumerate(_ v: Int, _ seen: Set<Int>, _ total: Int) {
                    if seen.contains(v) {
                        cycle = true
                        return
                    }
                    counts[source][v] += 1
                    minima[source][v] = min(total, minima[source][v, default: Int.max])
                    let best = maxima[source][v, default: Int.min]
                    if total > best { optimal[source][v] = 0 }
                    if total >= best { optimal[source][v] += 1 }
                    maxima[source][v] = max(total, best)
                    for (w, weight) in rows[v] { enumerate(w, seen.union([v]), total + weight) }
                }
                enumerate(source, [], 0)
            }
            let checked = graph.acyclicView()
            guard (checked == nil) == cycle else {
                Issue.record("Cycle mismatch at mask \(mask)")
                return
            }
            guard let dag = checked else { continue }
            accepted += 1
            for v in ids {
                guard let forward = dag.pathCounts(from: v), let backward = dag.reversed().pathCounts(from: v),
                    dag.checkedShortestDistances(from: v, weight: .value) == minima[v],
                    dag.checkedLongestDistances(from: v, weight: .value) == maxima[v]
                else {
                    Issue.record("Distance row mismatch at mask \(mask), source \(v)")
                    return
                }
                for w in ids {
                    let critical = dag.longestPathSubgraph(from: v, to: w, weight: .value)
                    guard forward[w] == counts[v][w], backward[w] == counts[w][v],
                        (critical == nil) == (counts[v][w] == 0),
                        (critical?.pathCounts(from: v)?[w] ?? 0) == optimal[v][w]
                    else {
                        Issue.record("Count mismatch at mask \(mask), pair \(v), \(w)")
                        return
                    }
                }
            }
            let sub = dag.filterVertices { $0 != 0 }
            for v in 1 ... 3 {
                let restricted = sub.reversed().pathCounts(from: v)
                for w in 1 ... 3 where restricted?[w] != counts[w][v] - counts[w][0] * counts[0][v] {
                    Issue.record("Deleted-vertex mismatch at mask \(mask), pair \(w), \(v)")
                    return
                }
            }
        }
        #expect(accepted == 543)
    }
#endif
