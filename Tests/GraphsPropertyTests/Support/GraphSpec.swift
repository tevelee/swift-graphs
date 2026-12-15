import Foundation
import GraphChecks
import Graphs
import PropertyBased
import Testing

/// Generated inputs per property. Set `PROPERTY_ITERATIONS` for longer runs.
let iterations: Int = ProcessInfo.processInfo.environment["PROPERTY_ITERATIONS"].flatMap(Int.init) ?? 100

typealias GraphSpec = GraphChecks.GraphSpec
typealias Arc = GraphChecks.Arc

extension GraphSpec: CustomTestStringConvertible {
    public var testDescription: String { debugDescription }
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
    ///   - spec: The vertices and arcs to insert into the adjacency list.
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

    func route(_ path: Path<Vertex, Edge>) -> Route {
        Route(source: id(path.source), destination: id(path.destination), vertices: path.vertices.map(id), edges: path.edges.map(id))
    }

    func walkProblem(_ path: Path<Vertex, Edge>, from source: Int, to destination: Int) -> String? {
        do {
            _ = try spec.walkCost(route(path), from: source, to: destination)
            return nil
        } catch { return error.description }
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
    // Property fixtures store the tested capacity in the generated weight.
    func minimumCutCapacity(from source: Int, to target: Int) -> Int {
        minimumCutCapacity(from: source, to: target) { $0.weight }
    }

    var globalMinimumCut: Int { minimumCutWeight { $0.weight } }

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
