/// How often neighbors of a vertex are neighbors of each other.
public struct TriangleCounts<Vertex: Hashable> {
    /// The number of groups of three vertices that are all connected to each other.
    public let count: Int
    /// The share of all pairs of neighbors of the same vertex that are connected, between 0 and 1.
    ///
    /// Vertices with many neighbors have the most influence on it. ``averageClustering`` counts each vertex the same.
    public let transitivity: Double
    /// The mean of ``clustering(of:)`` over all vertices, between 0 and 1.
    public let averageClustering: Double
    @usableFromInline let corners: [Vertex: (triangles: Int, pairs: Int)]

    @inlinable
    init(vertices: [Vertex], triangles: [Int], degrees: [Int]) {
        let pairs = degrees.map { $0 * ($0 - 1) / 2 }
        let (connected, all) = (triangles.reduce(0, +), pairs.reduce(0, +))
        count = connected / 3
        transitivity = all == 0 ? 0 : Double(connected) / Double(all)
        corners = Dictionary(uniqueKeysWithValues: zip(vertices, zip(triangles, pairs).map { ($0, $1) }))
        let clustering = zip(triangles, pairs).reduce(0) { $1.1 == 0 ? $0 : $0 + Double($1.0) / Double($1.1) }
        averageClustering = vertices.isEmpty ? 0 : clustering / Double(vertices.count)
    }

    /// The number of triangles that a vertex belongs to, or zero if the graph has no such vertex.
    @inlinable
    public func count(at vertex: Vertex) -> Int { corners[vertex]?.triangles ?? 0 }

    /// The share of a vertex's pairs of neighbors that are connected to each other, between 0 and 1.
    ///
    /// It is 1 for somebody whose friends all know each other, and 0 for somebody with fewer than two friends.
    @inlinable
    public func clustering(of vertex: Vertex) -> Double {
        guard let corner = corners[vertex], corner.pairs > 0 else { return 0 }
        return Double(corner.triangles) / Double(corner.pairs)
    }
}

extension TriangleCounts: Sendable where Vertex: Sendable {}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Counts the triangles in the graph and at each vertex.
        ///
        /// Triangles show how tightly knit a network is. Somebody whose friends do not know each other connects separate groups.
        ///
        /// ```swift
        /// let triangles = friends.triangles()
        /// triangles.clustering(of: "Dan")   // 0.5: half of Dan's friends know each other
        /// triangles.averageClustering
        /// ```
        ///
        /// Neighbors count once, whatever the number and direction of the edges between them. Loops do not count.
        ///
        /// - Complexity: Expected O(V + E√E).
        @inlinable
        public func triangles() -> TriangleCounts<VertexDescriptor> {
            let cancellation = GraphCancellation(Self.self)
            let neighbors = SimpleNeighbors(self)
            let degrees = neighbors.rows.map(\.count)
            // Look at each edge from the end with fewer neighbors only. That finds each triangle once and keeps the lists short.
            let later = neighbors.rows.enumerated().map { vertex, row in
                row.filter { (degrees[$0], $0) > (degrees[vertex], vertex) }
            }
            var triangles = [Int](repeating: 0, count: degrees.count)
            var isMarked = [Bool](repeating: false, count: degrees.count)
            for first in later.indices {
                guard !cancellation.hasRunOut else { break }
                for neighbor in later[first] { isMarked[neighbor] = true }
                for second in later[first] {
                    for third in later[second] where isMarked[third] {
                        triangles[first] += 1
                        triangles[second] += 1
                        triangles[third] += 1
                    }
                }
                for neighbor in later[first] { isMarked[neighbor] = false }
            }
            return TriangleCounts(vertices: neighbors.vertices, triangles: triangles, degrees: degrees)
        }
    }
#endif
