/// One directed edge of a generated graph. Parallel edges and loops are allowed unless a generator excludes them.
public struct Arc: Codable, Hashable, Sendable {
    /// Original source vertex ID.
    public var source: Int
    /// Original target vertex ID.
    public var target: Int
    /// Signed path weight.
    public var weight: Int
    /// Independent capacity for network queries.
    public var capacity: Int

    /// Creates an input edge. Its position in the input identifies it, even among parallel edges.
    public init(source: Int, target: Int, weight: Int, capacity: Int = 1) {
        self.source = source
        self.target = target
        self.weight = weight
        self.capacity = capacity
    }
}

/// A small directed multigraph given by its edge list. Vertices are `0 ..< vertexCount`.
///
/// Properties build a library graph from this description and compare the library's answer
/// with an independent calculation over the edge list.
public struct GraphSpec: Hashable, Sendable, CustomDebugStringConvertible {
    /// Includes isolated vertices.
    public var vertexCount: Int
    /// Original edges, in insertion order.
    public var arcs: [Arc]

    /// Uses integer vertex IDs in `0 ..< vertexCount`.
    public init(vertexCount: Int, arcs: [Arc]) {
        self.vertexCount = vertexCount
        self.arcs = arcs
    }

    /// All input vertex IDs.
    public var vertices: Range<Int> { 0 ..< vertexCount }
    /// Whether an edge joins a vertex to itself.
    public var hasLoops: Bool { arcs.contains { $0.source == $0.target } }

    /// Compact rendering for reduced counterexamples.
    public var debugDescription: String {
        let list = arcs.map { "\($0.source)→\($0.target):\($0.weight)" }.joined(separator: " ")
        return "GraphSpec(\(vertexCount) vertices; \(list.isEmpty ? "no edges" : list))"
    }
}
