import Foundation
import FuzzInputs
import GraphChecks
import Graphs

typealias Vertex = AdjacencyList.VertexDescriptor
typealias Edge = AdjacencyList.EdgeDescriptor

/// Crashes, hangs and broken cross-checks between strategies. No input here is outside the documented domain:
/// weights are finite and non-negative, and capacity and cost totals fit in `Int`.
@_cdecl("LLVMFuzzerTestOneInput")
public func fuzzAlgorithms(_ start: UnsafeRawPointer?, _ count: Int) -> CInt {
    guard let start, let input = GraphInput(UnsafeRawBufferPointer(start: start, count: count)) else { return 0 }
    exercise(input)
    return 0
}

private func exercise(_ input: GraphInput) {
    let spec = input.graph
    var graph = AdjacencyList()
    let vertices = spec.vertices.map { _ in graph.addVertex() }
    let vertexIDs = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
    var ids: [Edge: Int] = [:]
    for (id, arc) in spec.arcs.enumerated() {
        guard let edge = graph.addEdge(from: vertices[arc.source], to: vertices[arc.target]) else { fatalError("addEdge failed") }
        guard ids.updateValue(id, forKey: edge) == nil else { fatalError("reused an edge descriptor") }
    }
    let edgeIDs = ids
    let weight = CostDefinition<AdjacencyList, Double> { edge, _ in Double(spec.arcs[edgeIDs[edge]!].weight) }
    let capacity = CostDefinition<AdjacencyList, Int> { edge, _ in spec.arcs[edgeIDs[edge]!].capacity }
    let s = vertices[input.source]
    let t = vertices[input.target]

    let reference = spec.distances(from: input.source)
    let dijkstra = graph.shortestDistances(from: s, using: .dijkstra(weight: .nonnegative(weight)))
    let bellman = graph.shortestPaths(from: s, using: .bellmanFord(weight: weight))
    let spfa = graph.shortestPaths(from: s, using: .spfa(weight: weight))
    let floyd = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
    let johnson = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: weight))
    let hierarchy = graph.contractionHierarchy(weight: .nonnegative(weight))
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
    let reversed = spec.arcs.map { Arc(source: $0.target, target: $0.source, weight: $0.weight) }
    let remaining = GraphSpec(vertexCount: spec.vertexCount, arcs: reversed).distances(from: input.target)
    let estimates = Dictionary(
        uniqueKeysWithValues: vertices.enumerated().map { i, v in
            (v, i.isMultiple(of: 2) ? Double(remaining[i] ?? 0) : 0)
        }
    )
    let heuristic = Heuristic<AdjacencyList, Double> { v, _ in estimates[v]! }
    func check(_ name: String, _ path: Path<Vertex, Edge>?) {
        let route = path.map { path in
            Route(
                source: vertexIDs[path.source] ?? -1,
                destination: vertexIDs[path.destination] ?? -1,
                vertices: path.vertices.map { vertexIDs[$0] ?? -1 },
                edges: path.edges.map { edgeIDs[$0] ?? -1 }
            )
        }
        do {
            try spec.validateShortestPath(route, from: input.source, to: input.target, optimum: reference[input.target].map(Double.init))
        } catch { fatalError("\(name) \(error) on \(input)") }
    }
    check("Dijkstra", graph.shortestPath(from: s, to: t, using: .dijkstra(weight: .nonnegative(weight))))
    check("A*", graph.shortestPath(from: s, to: t, using: .aStar(weight: .nonnegative(weight), heuristic: heuristic)))
    check("bidirectional Dijkstra", graph.shortestPath(from: s, to: t, using: .bidirectionalDijkstra(weight: .nonnegative(weight))))
    check("contraction hierarchy", hierarchy.shortestPath(from: s, to: t))
    check("Bellman–Ford", bellman.path(to: t, in: graph))
    check("SPFA", spfa.path(to: t, in: graph))
    check("Johnson", johnson.path(from: s, to: t, in: graph))
    check("Floyd–Warshall", floyd.path(from: s, to: t, in: graph))
    _ = graph.kShortestPaths(from: s, to: t, k: 3, using: .yen(weight: .nonnegative(weight)))
    let hops = graph.unweightedDistances(from: s)
    precondition(vertices.map { hops[$0] } == spec.hops(from: input.source), "wrong hop distances")

    // Flows: the three maximum-flow strategies must agree.
    if s != t {
        let values = [
            graph.maximumFlow(from: s, to: t, using: .fordFulkerson(capacityCost: capacity)).flowValue,
            graph.maximumFlow(from: s, to: t, using: .edmondsKarp(capacityCost: capacity)).flowValue,
            graph.maximumFlow(from: s, to: t, using: .dinic(capacityCost: capacity)).flowValue,
        ]
        precondition(Set(values).count == 1, "maximum-flow strategies disagree: \(values)")
        if spec.vertexCount <= 7 {
            let optimum = spec.minimumCutCapacity(from: input.source, to: input.target) { $0.capacity }
            precondition(values[0] == optimum, "flow differs from minimum cut")
        }
        // Total cost is flow times route cost. With 48 edges, 2^30 capacities and 2^20 unit costs it stays below 2^62.
        let smallCapacity = CostDefinition<AdjacencyList, Int> { edge, _ in min(spec.arcs[edgeIDs[edge]!].capacity, 1 << 30) }
        let unit = CostDefinition<AdjacencyList, Int> { edge, _ in min(spec.arcs[edgeIDs[edge]!].capacity, 1 << 20) }
        _ = graph.minimumCostFlow(from: s, to: t, capacity: smallCapacity, unitCost: unit, demand: nil)
    }

    // Structure and analysis: no traps, no hangs.
    let undirected = graph.undirected()
    _ = graph.stronglyConnectedComponents(using: .tarjan())
    _ = graph.stronglyConnectedComponents(using: .kosaraju())
    _ = graph.topologicalSort(using: .kahn())
    _ = undirected.connectedComponents(using: .unionFind())
    let bridges = undirected.articulationPoints()
    let bridgeIDs = Set(spec.bridges)
    precondition(bridges.bridges.map { edgeIDs[$0.base]! }.sorted() == bridgeIDs.sorted(), "incorrect bridge list")
    let forests = [
        undirected.minimumSpanningTree(using: .kruskal(weight: undirected.costFromBase(weight))).totalWeight,
        undirected.minimumSpanningTree(using: .prim(weight: undirected.costFromBase(weight))).totalWeight,
        undirected.minimumSpanningTree(using: .boruvka(weight: undirected.costFromBase(weight))).totalWeight,
    ]
    let optimum = Double(spec.minimumForestWeight)
    precondition(forests.allSatisfy { $0 == optimum }, "spanning forest weights disagree: \(forests)")
    let cut = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(weight)))
    precondition((cut != nil) == (spec.vertexCount >= 2), "incorrect cut existence")
    if let cut, spec.vertexCount <= 7 {
        precondition(cut.cutWeight == spec.minimumCutWeight { Double($0.weight) }, "wrong global cut weight")
    }
    for vertex in vertices {
        for edge in undirected.outgoingEdges(of: vertex) {
            precondition(bridges.isBridge(edge) == bridgeIDs.contains(edgeIDs[edge.base]!), "bridge lookup disagrees with bridge list")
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
    _ = undirected.orderVertices(using: .reverseCuthillMcKee())
    _ = graph.centrality(using: .betweenness(normalized: false))
    _ = graph.centrality(using: .closeness())
    _ = graph.centrality(using: .pageRank(maxIterations: 200, tolerance: 1e-9))
    _ = graph.eulerianPath()
    _ = graph.planarEmbedding()
    precondition(graph.findIsomorphism(to: graph, using: .vf2()) != nil, "VF2 finds no automorphism")
    if spec.vertexCount <= 9 { _ = graph.hamiltonianPath(using: .backtracking()) }
}

@main
enum FuzzAlgorithmsMain {
    static func main() {
        if CommandLine.arguments.dropFirst().first == "--check-regressions" {
            for example in PathExample.regressions {
                print("Checking \(example.name)")
                exercise(GraphInput(example))
            }
            return
        }
        runFuzzer(fuzzAlgorithms)
    }
}
