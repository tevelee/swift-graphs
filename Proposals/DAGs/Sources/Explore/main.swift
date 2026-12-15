import Graphs

// Keep the edges of every longest path, then count paths in that DAG.
let network = WeightedGraph<String, Int> {
    ("S", "A", 2)
    ("S", "B", 1)
    ("A", "C", 3)
    ("B", "C", 4)
    ("A", "T", 1)
    ("C", "T", -1)
    ("S", "T", 2)
}
var visits = 0
let dag = network.acyclicView(using: .kahn().observing(.vertexDiscovered) { _ in visits += 1 })!
precondition(visits == network.vertexCount)
let prefix = dag.longestDistances(from: "S", weight: .value)
let suffix = dag.reversed().longestDistances(from: "T", weight: .value)
let optimum = prefix["T"]!
let critical = dag.filterEdges { e in
    guard let a = prefix[e.source], let b = suffix[e.destination] else { return false }
    return a + network[e] + b == optimum
}
let all = dag.pathCounts(from: "S")["T"]!
let entering = critical.pathCounts(from: "S")
let leaving = critical.reversed().pathCounts(from: "T")
let tied = entering["T"]!
let required = critical.topologicalOrder.filter { v in entering[v]! * leaving[v]! == tied }
precondition(Array(required) == ["S", "C", "T"])
let reduced = network.transitiveReduction()!.pathCount(from: "S", to: "T")!
print("All paths, longest cost, longest paths, paths after reduction", all, optimum, tied, reduced)
precondition((all, optimum, tied, reduced) == (4, 4, 2, 2))
precondition(critical.reversed().pathCounts(from: "T")["S"] == 2)

precondition(visits == network.vertexCount)
let shortest = dag.shortestDistances(from: "S", weight: .value)
precondition(shortest["T"] == 2)

// Addition counts paths. Union counts distinct reachable vertices, even through a diamond.
let reachable = dag.reversed().propagated(
    initial: { Set([$0]) },
    along: { set, _ in set },
    combining: { $0.union($1) }
)
precondition(reachable["S"] == ["S", "A", "B", "C", "T"])
print("Reachable from S, including S", reachable["S"]!.sorted())
// A native order is enough, even when vertices() starts with the leaves.
let star = StarGraph(n: 3)
let counts = star.pathCounts(from: star.root)
precondition(counts == [0: 1, 1: 1, 2: 1, 3: 1])
precondition(star.reversed().pathCounts(from: 2)[star.root] == 1)

checkDAGs()
checkBoundaries()
