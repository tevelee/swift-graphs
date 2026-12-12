import Foundation
import Graphs

typealias Vertex = AdjacencyList.VertexDescriptor
typealias Edge = AdjacencyList.EdgeDescriptor

/// Edge weights and capacities, including values far from the small integers that tests use.
/// Every capacity is at most `Int.max / 64` and a graph has at most 48 edges, so total capacity fits in `Int`.
private let magnitudes: [Int] = [0, 1, 2, 3, 5, 9, 100, 65_536, 1 << 40, Int.max >> 6]

/// Reads a graph from bytes: the vertex count, then three bytes per edge (source, target, magnitude index).
/// One more byte picks the endpoints of point queries.
private struct Input {
    var count: Int
    var arcs: [(source: Int, target: Int, weight: Int)] = []
    var source = 0
    var target = 0

    init?(_ bytes: UnsafeRawBufferPointer) {
        guard bytes.count >= 2 else { return nil }
        count = 1 + Int(bytes[0] % 14)
        source = Int(bytes[1]) % count
        target = Int(bytes[1] >> 4) % count
        var i = 2
        while i + 2 < bytes.count && arcs.count < 48 {
            arcs.append((Int(bytes[i]) % count, Int(bytes[i + 1]) % count, magnitudes[Int(bytes[i + 2]) % magnitudes.count]))
            i += 3
        }
    }

    // Independent of the Graphs types, priority queues and storage. After k rounds each
    // entry is the best cost of a walk with at most k edges. Nonnegative costs suffice.
    func distances(reversed: Bool = false) -> [Int?] {
        var best = [Int?](repeating: nil, count: count)
        best[reversed ? target : source] = 0
        for _ in 1 ..< count {
            let previous = best
            for arc in arcs {
                let (u, v) = reversed ? (arc.target, arc.source) : (arc.source, arc.target)
                guard let prefix = previous[u] else { continue }
                let cost = prefix + min(arc.weight, 1 << 40)
                if cost < (best[v] ?? Int.max) { best[v] = cost }
            }
            if best == previous { break }
        }
        return best
    }
}

/// Crashes, hangs and broken cross-checks between strategies. No input here is outside the documented domain:
/// weights are finite and non-negative, and capacity and cost totals fit in `Int`.
@_cdecl("LLVMFuzzerTestOneInput")
public func fuzzAlgorithms(_ start: UnsafeRawPointer?, _ count: Int) -> CInt {
    guard let start, let input = Input(UnsafeRawBufferPointer(start: start, count: count)) else { return 0 }
    var graph = AdjacencyList()
    let vertices = (0 ..< input.count).map { _ in graph.addVertex() }
    var weights: [Edge: Int] = [:]
    for arc in input.arcs {
        guard let edge = graph.addEdge(from: vertices[arc.source], to: vertices[arc.target]) else { fatalError("addEdge failed") }
        weights[edge] = arc.weight
    }
    let lookup = weights
    // Path weights stop at 2^40 so every route cost is an exact Double and strategies can be compared with ==.
    let weight = CostDefinition<AdjacencyList, Double> { edge, _ in Double(min(lookup[edge]!, 1 << 40)) }
    let capacity = CostDefinition<AdjacencyList, Int> { edge, _ in lookup[edge]! }
    let s = vertices[input.source]
    let t = vertices[input.target]

    let reference = input.distances()
    let dijkstra = graph.shortestDistances(from: s, using: .dijkstra(weight: weight))
    let bellman = graph.shortestPaths(from: s, using: .bellmanFord(weight: weight))
    let spfa = graph.shortestPaths(from: s, using: .spfa(weight: weight))
    let floyd = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
    let johnson = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: weight))
    let hierarchy = graph.contractionHierarchy(weight: weight)
    for (index, v) in vertices.enumerated() {
        let expected = reference[index].map(Double.init)
        let cost = expected.map(Cost.finite) ?? Cost<Double>.infinite
        guard dijkstra[v] == expected, hierarchy.shortestDistance(from: s, to: v) == expected,
            bellman.distance(to: v) == cost, spfa.distance(to: v) == cost,
            floyd.distance(from: s, to: v) == cost, johnson.distance(from: s, to: v) == cost
        else {
            fatalError(
                """
                \(input.source) → \(index) expected \(cost), Dijkstra \(String(describing: dijkstra[v])), \
                hierarchy \(String(describing: hierarchy.shortestDistance(from: s, to: v))), \
                Bellman–Ford \(String(describing: bellman.distance(to: v))), SPFA \(String(describing: spfa.distance(to: v))), \
                Floyd–Warshall \(String(describing: floyd.distance(from: s, to: v))), Johnson \(String(describing: johnson.distance(from: s, to: v)))
                """
            )
        }
    }
    // Alternating exact lower bounds with zero makes an admissible heuristic that
    // can require reopening an expanded vertex.
    let remaining = input.distances(reversed: true)
    let estimates = Dictionary(
        uniqueKeysWithValues: vertices.enumerated().map { i, v in
            (v, i.isMultiple(of: 2) ? Double(remaining[i] ?? 0) : 0)
        }
    )
    let heuristic = Heuristic<AdjacencyList, Double> { v, _ in estimates[v]! }
    func check(_ name: String, _ path: Path<Vertex, Edge>?) {
        let expected = reference[input.target]
        guard let path else {
            if let expected { fatalError("\(name) expected cost \(expected), got no path for \(input)") }
            return
        }
        guard path.source == s, path.destination == t, path.vertices.first == s, path.vertices.last == t,
            path.edges.count + 1 == path.vertices.count
        else {
            fatalError("\(name) returned malformed path \(path) for \(input)")
        }
        var total = 0
        for (i, edge) in path.edges.enumerated() {
            guard graph.source(of: edge) == path.vertices[i], graph.destination(of: edge) == path.vertices[i + 1],
                let value = lookup[edge]
            else {
                fatalError("\(name) returned a broken walk at edge \(i) for \(input)")
            }
            total += min(value, 1 << 40)
        }
        guard total == expected else {
            fatalError("\(name) expected \(String(describing: expected)), got \(total) for \(input)")
        }
    }
    check("Dijkstra", graph.shortestPath(from: s, to: t, using: .dijkstra(weight: weight)))
    check("A*", graph.shortestPath(from: s, to: t, using: .aStar(weight: weight, heuristic: heuristic)))
    check("bidirectional Dijkstra", graph.shortestPath(from: s, to: t, using: .bidirectionalDijkstra(weight: weight)))
    check("contraction hierarchy", hierarchy.shortestPath(from: s, to: t))
    check("Bellman–Ford", bellman.path(to: t, in: graph))
    check("SPFA", spfa.path(to: t, in: graph))
    check("Johnson", johnson.path(from: s, to: t, in: graph))
    check("Floyd–Warshall", floyd.path(from: s, to: t, in: graph))
    _ = graph.kShortestPaths(from: s, to: t, k: 3, using: .yen(weight: weight))
    _ = graph.unweightedDistances(from: s)

    // Flows: the three maximum-flow strategies must agree.
    if s != t {
        let values = [
            graph.maximumFlow(from: s, to: t, using: .fordFulkerson(capacityCost: capacity)).flowValue,
            graph.maximumFlow(from: s, to: t, using: .edmondsKarp(capacityCost: capacity)).flowValue,
            graph.maximumFlow(from: s, to: t, using: .dinic(capacityCost: capacity)).flowValue,
        ]
        precondition(Set(values).count == 1, "maximum-flow strategies disagree: \(values)")
        // Total cost is flow times route cost. With 48 edges, 2^30 capacities and 2^20 unit costs it stays below 2^62.
        let smallCapacity = CostDefinition<AdjacencyList, Int> { edge, _ in min(lookup[edge]!, 1 << 30) }
        let unit = CostDefinition<AdjacencyList, Int> { edge, _ in min(lookup[edge]!, 1 << 20) }
        _ = graph.minimumCostFlow(from: s, to: t, capacity: smallCapacity, unitCost: unit, demand: nil)
    }

    // Structure and analysis: no traps, no hangs.
    let undirected = graph.undirected()
    _ = graph.stronglyConnectedComponents(using: .tarjan())
    _ = graph.stronglyConnectedComponents(using: .kosaraju())
    _ = graph.topologicalSort(using: .kahn())
    _ = undirected.connectedComponents(using: .unionFind())
    let bridges = undirected.articulationPoints()
    let bridgeIDs = Set(bridges.bridges.map(\.base))
    let forests = [
        undirected.minimumSpanningTree(using: .kruskal(weight: undirected.costFromBase(weight))).totalWeight,
        undirected.minimumSpanningTree(using: .prim(weight: undirected.costFromBase(weight))).totalWeight,
        undirected.minimumSpanningTree(using: .boruvka(weight: undirected.costFromBase(weight))).totalWeight,
    ]
    precondition(Set(forests).count == 1, "spanning forest weights disagree: \(forests)")
    let cut = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(weight)))
    for vertex in vertices {
        for edge in undirected.outgoingEdges(of: vertex) {
            precondition(bridges.isBridge(edge) == bridgeIDs.contains(edge.base), "bridge lookup disagrees with bridge list")
            if let cut, let neighbor = undirected.destination(of: edge) {
                let crosses = cut.partitionA.contains(vertex) != cut.partitionA.contains(neighbor)
                precondition(cut.isCutEdge(edge) == crosses, "cut lookup disagrees with partition")
            }
        }
    }
    _ = graph.colorGraph(using: .dsatur())
    _ = graph.colorGraph(using: .welshPowell())
    _ = undirected.findCliques()
    _ = undirected.detectCommunities()
    _ = undirected.orderVertices()
    _ = undirected.orderVerticesForBandwidthReduction()
    _ = graph.centrality(using: .betweenness(normalized: false))
    _ = graph.centrality(using: .closeness())
    _ = graph.centrality(using: .pageRank(maxIterations: 200, tolerance: 1e-9))
    _ = graph.eulerianPath()
    _ = graph.planarEmbedding()
    precondition(graph.findIsomorphism(to: graph, using: .vf2()) != nil, "VF2 finds no automorphism")
    if input.count <= 9 { _ = graph.hamiltonianPath(using: .backtracking()) }
    return 0
}

/// SwiftPM renames an executable's entry point, so libFuzzer's own `main` is never linked.
/// This entry point hands the arguments to libFuzzer's driver instead.
@main
enum FuzzAlgorithmsMain {
    static func main() {
        var argc = CommandLine.argc
        var argv = CommandLine.unsafeArgv
        exit(runFuzzerDriver(&argc, &argv) { data, size in fuzzAlgorithms(UnsafeRawPointer(data), size) })
    }
}

@_silgen_name("LLVMFuzzerRunDriver")
func runFuzzerDriver(
    _ argc: UnsafeMutablePointer<CInt>,
    _ argv: UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>>,
    _ callback: @convention(c) (UnsafePointer<UInt8>?, Int) -> CInt
) -> CInt
