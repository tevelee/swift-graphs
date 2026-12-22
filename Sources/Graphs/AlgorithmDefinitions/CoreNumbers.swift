/// How tightly each vertex is tied into a graph.
///
/// A vertex has core number 3 if it belongs to a group in which everybody has at least 3 neighbors, but to no such group with 4.
public struct CoreNumbers<Vertex: Hashable> {
    /// The core number of each vertex.
    public let values: [Vertex: Int]
    /// The highest core number, or zero for an empty graph.
    public let maximum: Int
    @usableFromInline let order: [Vertex]

    @inlinable
    init(vertices: [Vertex], numbers: [Int]) {
        values = Dictionary(uniqueKeysWithValues: zip(vertices, numbers))
        maximum = numbers.max() ?? 0
        order = vertices
    }

    /// The core number of a vertex, or zero if the graph has no such vertex.
    @inlinable
    public subscript(vertex: Vertex) -> Int { values[vertex] ?? 0 }

    /// The largest set of vertices in which each has at least the given number of neighbors within the set.
    ///
    /// The set can consist of separate groups. Find them with the connected components of the filtered graph.
    /// - Returns: The vertices in graph order.
    @inlinable
    public func vertices(atLeast number: Int) -> [Vertex] { order.filter { self[$0] >= number } }
}

extension CoreNumbers: Sendable where Vertex: Sendable {}
extension CoreNumbers: Equatable {}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds out how tightly each vertex is tied into the graph.
        ///
        /// Unlike the number of neighbors, this is not fooled by somebody with many casual contacts. Use it to find the inner circle of a
        /// social network, or to leave out loosely attached vertices before a slower analysis.
        ///
        /// ```swift
        /// let cores = friends.coreNumbers()
        /// let innerCircle = cores.vertices(atLeast: cores.maximum)
        /// let regulars = friends.filterVertices { cores[$0] >= 2 }
        /// ```
        ///
        /// Neighbors count once, whatever the number and direction of the edges between them. Loops do not count.
        ///
        /// - Complexity: Expected O(V + E log D), where D is the highest number of edges at a vertex.
        @inlinable
        public func coreNumbers() -> CoreNumbers<VertexDescriptor> {
            let cancellation = GraphCancellation(Self.self)
            let neighbors = SimpleNeighbors(self)
            var degrees = neighbors.rows.map(\.count)

            // Keep the vertices sorted by their number of remaining neighbors. `starts` holds where each number begins.
            var starts = [Int](repeating: 0, count: (degrees.max() ?? 0) + 2)
            for degree in degrees { starts[degree + 1] += 1 }
            for degree in starts.indices.dropFirst() { starts[degree] += starts[degree - 1] }
            var next = starts
            var sorted = [Int](repeating: 0, count: degrees.count)
            var positions = sorted
            for (vertex, degree) in degrees.enumerated() {
                positions[vertex] = next[degree]
                sorted[next[degree]] = vertex
                next[degree] += 1
            }

            // Take out the vertex with the fewest neighbors. That number is final, and each neighbor with more of them loses one.
            for index in sorted.indices {
                guard !cancellation.hasRunOut else { break }
                let vertex = sorted[index]
                for neighbor in neighbors.rows[vertex] where degrees[neighbor] > degrees[vertex] {
                    // Swap it with the first vertex of its number, and let the lower number end there.
                    let degree = degrees[neighbor]
                    let (from, to) = (positions[neighbor], starts[degree])
                    let first = sorted[to]
                    sorted.swapAt(from, to)
                    positions[neighbor] = to
                    positions[first] = from
                    starts[degree] += 1
                    degrees[neighbor] -= 1
                }
            }
            return CoreNumbers(vertices: neighbors.vertices, numbers: degrees)
        }
    }
#endif
