#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// The partition of all vertices in a spanning forest, including isolated vertices.
    @usableFromInline
    internal struct SpanningForestComponents<Vertex: Hashable> {
        @usableFromInline let vertices: [Vertex]
        @usableFromInline let indices: [Vertex: Int]
        /// A root stores the negative size of its tree. Other entries are parent indices.
        @usableFromInline var parents: [Int]
        @usableFromInline var count: Int

        @inlinable
        init(_ sequence: some Sequence<Vertex>) {
            vertices = Array(sequence)
            indices = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            parents = Array(repeating: -1, count: vertices.count)
            count = vertices.count
        }

        /// Resolve descriptors and weights once, before sorting or running merge rounds.
        @inlinable
        func weightedEdges<G: IncidenceGraph & EdgeListGraph, W>(
            in graph: G,
            weight: CostDefinition<G, W>,
            examining: (G.EdgeDescriptor) -> Void = { _ in }
        ) -> [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] where G.VertexDescriptor == Vertex {
            let edges = graph.edges()
            var result: [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] = []
            result.reserveCapacity(edges.underestimatedCount)
            for edge in edges {
                examining(edge)
                guard let start = graph.source(of: edge), let source = indices[start],
                    let end = graph.destination(of: edge), let destination = indices[end]
                else { continue }
                result.append((edge, source, destination, weight.costToExplore(edge, graph)))
            }
            return result
        }

        @inlinable
        mutating func root(of vertex: Int) -> Int {
            var index = vertex
            while parents[index] >= 0 {
                let parent = parents[index]
                if parents[parent] < 0 { return parent }
                parents[index] = parents[parent]
                index = parents[index]
            }
            return index
        }

        /// Joins two distinct roots previously returned by this partition.
        @inlinable
        mutating func join(_ first: Int, _ second: Int) {
            let (larger, smaller) = parents[first] <= parents[second] ? (first, second) : (second, first)
            parents[larger] += parents[smaller]
            parents[smaller] = larger
            count -= 1
        }
    }
#endif
