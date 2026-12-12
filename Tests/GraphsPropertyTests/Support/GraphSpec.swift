import Foundation
import Graphs
import PropertyBased
import Testing

/// Generated inputs per property. Set `PROPERTY_ITERATIONS` for longer runs.
let iterations: Int = ProcessInfo.processInfo.environment["PROPERTY_ITERATIONS"].flatMap(Int.init) ?? 100

/// One directed edge of a generated graph. Parallel edges and loops are allowed unless a generator excludes them.
struct Arc: Hashable, Sendable {
    var source: Int
    var target: Int
    var weight: Int
}

/// A small directed multigraph given by its edge list. Vertices are `0 ..< vertexCount`.
///
/// Properties build a library graph from this description and compare the library's answer
/// with an independent calculation over the edge list.
struct GraphSpec: Hashable, Sendable, CustomTestStringConvertible, CustomDebugStringConvertible {
    var vertexCount: Int
    var arcs: [Arc]

    var vertices: Range<Int> { 0 ..< vertexCount }
    var hasLoops: Bool { arcs.contains { $0.source == $0.target } }

    var testDescription: String {
        let list = arcs.map { "\($0.source)→\($0.target):\($0.weight)" }.joined(separator: " ")
        return "GraphSpec(\(vertexCount) vertices; \(list.isEmpty ? "no edges" : list))"
    }

    /// PropertyBased prints a property's inputs as a tuple, whose elements use this description.
    var debugDescription: String { testDescription }
}

enum GraphGen {
    static let maximumVertices = 7

    /// Small directed multigraphs.
    ///
    /// The highest edge endpoint sets the vertex count, plus up to two isolated vertices.
    /// Deleting an edge or shrinking an endpoint therefore also shrinks the vertex count.
    ///
    /// A uniformly drawn span folds every endpoint into its first `span` vertices. PropertyBased
    /// has no size ramp, and without the span a one-vertex graph with a self-loop appeared in
    /// about one input in two thousand: too rare for the default run to reach the bug that
    /// `bipartiteCheckMatchesExhaustiveTwoColoring` in GapProperties.swift replays.
    static func graph(
        edges: ClosedRange<Int> = 0 ... 14,
        weights: ClosedRange<Int> = 0 ... 9,
        loops: Bool = true,
        parallel: Bool = true,
        recordsSeed: Bool = true
    ) -> Generator<GraphSpec, some SendableSequenceType> {
        let last = maximumVertices - 1
        return zip(
            recordsSeed ? Replay.probe : Replay.skip,
            Gen.int(in: 1 ... maximumVertices),
            Gen.int(in: 0 ... 2),
            zip(Gen.int(in: 0 ... last), Gen.int(in: 0 ... last), Gen.int(in: weights)).array(of: edges)
        )
        .map { _, span, isolated, raw in
            var seen = Set<[Int]>()
            var arcs: [Arc] = []
            for (rawSource, rawTarget, weight) in raw {
                let source = rawSource % span
                let target = rawTarget % span
                if !loops && source == target { continue }
                if !parallel && !seen.insert([source, target]).inserted { continue }
                arcs.append(Arc(source: source, target: target, weight: weight))
            }
            let highest = arcs.map { max($0.source, $0.target) }.max() ?? -1
            return GraphSpec(vertexCount: min(maximumVertices, max(1, highest + 1 + isolated)), arcs: arcs)
        }
    }

    /// A vertex selector. Properties reduce it modulo the vertex count.
    static var vertex: Generator<Int, some SendableSequenceType> { Gen.int(in: 0 ... maximumVertices - 1) }

    /// Random sort keys. Properties turn them into a permutation of the vertices.
    static var keys: Generator<[Int], some SendableSequenceType> { Gen.int(in: 0 ... 999).array(of: maximumVertices) }
}

/// Positions of `keys` in sorted order, ties broken by index: a permutation of `0 ..< count`.
func permutation(_ keys: [Int], count: Int) -> [Int] {
    let order = (0 ..< count).sorted { (keys[$0], $0) < (keys[$1], $1) }
    var rank = Array(repeating: 0, count: count)
    for (position, vertex) in order.enumerated() { rank[vertex] = position }
    return rank
}

// MARK: - Library graph

/// A library `AdjacencyList` built from a `GraphSpec`, with lookups between descriptors and spec IDs.
struct Built {
    typealias Vertex = AdjacencyList.VertexDescriptor
    typealias Edge = AdjacencyList.EdgeDescriptor

    let spec: GraphSpec
    let graph: AdjacencyList
    let vertices: [Vertex]
    let edges: [Edge]
    let vertexIDs: [Vertex: Int]
    let edgeIDs: [Edge: Int]

    /// - Parameters:
    ///   - insertion: Optional order in which to insert vertices. Spec vertex `v` is added at position `insertion[v]`.
    ///   - edgeOrder: Optional order in which to insert edges, as a permutation of edge IDs.
    init(_ spec: GraphSpec, insertion: [Int]? = nil, edgeOrder: [Int]? = nil) {
        self.spec = spec
        var graph = AdjacencyList()
        var vertices = [Vertex?](repeating: nil, count: spec.vertexCount)
        let order = insertion.map { rank in spec.vertices.sorted { rank[$0] < rank[$1] } } ?? Array(spec.vertices)
        for v in order { vertices[v] = graph.addVertex() }
        let resolved = vertices.map { $0! }
        var edges = [Edge?](repeating: nil, count: spec.arcs.count)
        for id in edgeOrder ?? Array(spec.arcs.indices) {
            let arc = spec.arcs[id]
            edges[id] = graph.addEdge(from: resolved[arc.source], to: resolved[arc.target])
        }
        self.graph = graph
        self.vertices = resolved
        self.edges = edges.map { $0! }
        vertexIDs = Dictionary(uniqueKeysWithValues: resolved.enumerated().map { ($1, $0) })
        edgeIDs = Dictionary(uniqueKeysWithValues: self.edges.enumerated().map { ($1, $0) })
    }

    var weight: CostDefinition<AdjacencyList, Double> {
        let arcs = spec.arcs
        let ids = edgeIDs
        return .init { edge, _ in Double(arcs[ids[edge]!].weight) }
    }

    var capacity: CostDefinition<AdjacencyList, Int> {
        let arcs = spec.arcs
        let ids = edgeIDs
        return .init { edge, _ in arcs[ids[edge]!].weight }
    }

    func id(_ vertex: Vertex) -> Int { vertexIDs[vertex] ?? -1 }
    func id(_ edge: Edge) -> Int { edgeIDs[edge] ?? -1 }

    /// Why a path is not a walk from `source` to `destination` along original edges, or `nil` when it is.
    func walkProblem(_ path: Path<Vertex, Edge>, from source: Int, to destination: Int) -> String? {
        let vs = path.vertices.map(id)
        let es = path.edges.map(id)
        guard id(path.source) == source, id(path.destination) == destination else { return "wrong endpoints \(id(path.source))→\(id(path.destination))" }
        guard vs.first == source, vs.last == destination else { return "vertex list \(vs) does not run from \(source) to \(destination)" }
        guard es.count + 1 == vs.count else { return "\(es.count) edges for \(vs.count) vertices" }
        for (i, e) in es.enumerated() {
            guard spec.arcs.indices.contains(e) else { return "unknown edge" }
            let arc = spec.arcs[e]
            guard arc.source == vs[i], arc.target == vs[i + 1] else { return "edge \(e) does not join \(vs[i]) and \(vs[i + 1])" }
        }
        return nil
    }

    func cost(_ path: Path<Vertex, Edge>) -> Int { path.edges.reduce(0) { $0 + spec.arcs[id($1)].weight } }

    /// A path in spec numbering, for failure reports: `0 → 3 → 5 via edges [2, 7], cost 7`.
    func describe(_ path: Path<Vertex, Edge>?) -> String {
        guard let path else { return "no path" }
        let vertices = path.vertices.map { vertexIDs[$0].map(String.init) ?? "?" }.joined(separator: " → ")
        let edges = path.edges.map { edgeIDs[$0].map(String.init) ?? "?" }.joined(separator: ", ")
        let total = path.edges.allSatisfy { edgeIDs[$0] != nil } ? String(cost(path)) : "?"
        return "\(vertices) via edges [\(edges)], cost \(total)"
    }
}

extension Cost {
    var finiteValue: Weight? {
        if case .finite(let value) = self { return value }
        return nil
    }
}

// MARK: - Reference calculations over the edge list

extension GraphSpec {
    func outNeighbors(_ v: Int) -> [Int] { arcs.filter { $0.source == v }.map(\.target) }

    func neighbors(_ v: Int) -> Set<Int> {
        Set(
            arcs.flatMap { arc -> [Int] in
                if arc.source == v { return [arc.target] }
                if arc.target == v { return [arc.source] }
                return []
            }
        )
    }

    /// Bellman–Ford over the arc list. Weights are non-negative in every caller.
    func distances(from source: Int) -> [Int?] {
        var cost = [Int?](repeating: nil, count: vertexCount)
        cost[source] = 0
        for _ in 0 ..< vertexCount {
            var changed = false
            for arc in arcs {
                guard let start = cost[arc.source] else { continue }
                if start + arc.weight < (cost[arc.target] ?? .max) {
                    cost[arc.target] = start + arc.weight
                    changed = true
                }
            }
            if !changed { break }
        }
        return cost
    }

    func hops(from source: Int) -> [Int?] {
        var depth = [Int?](repeating: nil, count: vertexCount)
        depth[source] = 0
        var queue = [source]
        var cursor = 0
        while cursor < queue.count {
            let v = queue[cursor]
            cursor += 1
            for w in outNeighbors(v) where depth[w] == nil {
                depth[w] = depth[v]! + 1
                queue.append(w)
            }
        }
        return depth
    }

    /// Reflexive transitive closure.
    var reaches: [[Bool]] {
        var r = vertices.map { a in vertices.map { a == $0 } }
        for arc in arcs { r[arc.source][arc.target] = true }
        for k in vertices { for i in vertices where r[i][k] { for j in vertices where r[k][j] { r[i][j] = true } } }
        return r
    }

    var strongComponents: Set<Set<Int>> {
        let r = reaches
        return Set(vertices.map { v in Set(vertices.filter { r[v][$0] && r[$0][v] }) })
    }

    /// Union–find over the arcs, ignoring direction.
    var weakComponents: Set<Set<Int>> {
        var parent = Array(vertices)
        func root(_ v: Int) -> Int {
            var v = v
            while parent[v] != v {
                parent[v] = parent[parent[v]]
                v = parent[v]
            }
            return v
        }
        for arc in arcs { parent[root(arc.source)] = root(arc.target) }
        return Set(Dictionary(grouping: vertices, by: root).values.map(Set.init))
    }

    /// A directed cycle exists exactly when some arc closes a loop or lies inside a strong component.
    var hasDirectedCycle: Bool {
        let r = reaches
        return arcs.contains { $0.source == $0.target || r[$0.target][$0.source] }
    }

    /// Kruskal over the undirected arcs: minimum weight of a spanning forest.
    var minimumForestWeight: Int {
        var parent = Array(vertices)
        func find(_ v: Int) -> Int {
            var v = v
            while parent[v] != v { v = parent[v] }
            return v
        }
        var total = 0
        for arc in arcs.sorted(by: { $0.weight < $1.weight }) {
            let a = find(arc.source)
            let b = find(arc.target)
            if a != b {
                parent[a] = b
                total += arc.weight
            }
        }
        return total
    }

    func contains(_ mask: Int, _ v: Int) -> Bool { mask & (1 << v) != 0 }

    /// Minimum capacity of an `s`–`t` cut, by enumerating every vertex set containing `s` and not `t`.
    func minimumCutCapacity(from s: Int, to t: Int) -> Int {
        (0 ..< (1 << vertexCount)).filter { contains($0, s) && !contains($0, t) }.map { mask in
            arcs.filter { contains(mask, $0.source) && !contains(mask, $0.target) }.reduce(0) { $0 + $1.weight }
        }.min()!
    }

    /// Minimum weight of the edges crossing a nontrivial vertex bipartition, treating arcs as undirected.
    var globalMinimumCut: Int {
        (1 ..< (1 << (vertexCount - 1))).map { mask in
            arcs.filter { contains(mask, $0.source) != contains(mask, $0.target) }.reduce(0) { $0 + $1.weight }
        }.min()!
    }

    /// Every maximal clique of the underlying simple undirected graph, loops ignored.
    var maximalCliques: Set<Set<Int>> {
        let adjacent = vertices.map { v in neighbors(v).subtracting([v]) }
        var result = Set<Set<Int>>()
        for mask in 1 ..< (1 << vertexCount) {
            let members = vertices.filter { contains(mask, $0) }
            let isClique = members.allSatisfy { v in members.allSatisfy { $0 == v || adjacent[v].contains($0) } }
            let extendable = vertices.contains { v in !contains(mask, v) && members.allSatisfy { adjacent[v].contains($0) } }
            if isClique && !extendable { result.insert(Set(members)) }
        }
        return result
    }

    /// The same graph with vertex `v` renamed to `mapping[v]`.
    func relabeled(_ mapping: [Int]) -> GraphSpec {
        GraphSpec(vertexCount: vertexCount, arcs: arcs.map { Arc(source: mapping[$0.source], target: mapping[$0.target], weight: $0.weight) })
    }

    /// Sorted `source * n + target` codes, counting parallel edges.
    func arcCodes(under mapping: [Int]? = nil) -> [Int] {
        arcs.map { arc in
            let s = mapping?[arc.source] ?? arc.source
            let t = mapping?[arc.target] ?? arc.target
            return s * vertexCount + t
        }.sorted()
    }
}
