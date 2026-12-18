#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// One row per listed vertex. Parallel edges and self-loops retain
    /// their positions for repeated searches and power iterations.
    @usableFromInline
    struct CentralityRows {
        @usableFromInline let offsets: [Int]
        @usableFromInline let neighbors: [Int]

        @inlinable
        init(offsets: [Int], neighbors: [Int]) {
            self.offsets = offsets
            self.neighbors = neighbors
        }

        @inlinable
        init<G: IncidenceGraph>(_ graph: G, vertices: [G.VertexDescriptor]) where G.VertexDescriptor: Hashable {
            let indices = VertexOrdering(orderedVertices: vertices).vertexPositions
            var starts = [0]
            starts.reserveCapacity(vertices.count + 1)
            let cancellation = GraphCancellation(G.self)
            var targets: [Int] = []
            for vertex in vertices {
                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    if cancellation.hasRunOut { break }
                    if let target = graph.destination(of: edge), let index = indices[target] {
                        targets.append(index)
                    }
                }
                starts.append(targets.count)
            }
            offsets = starts
            neighbors = targets
        }
    }

    @usableFromInline
    struct CentralitySearch {
        @usableFromInline let rows: CentralityRows
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline var distances: IndexedPropertyMap<Int, Int?>
        @usableFromInline var order: [Int] = []

        @inlinable
        init<G: IncidenceGraph>(_ graph: G, vertices: [G.VertexDescriptor]) where G.VertexDescriptor: Hashable {
            rows = CentralityRows(graph, vertices: vertices)
            cancellation = GraphCancellation(G.self)
            distances = .indexed(count: vertices.count, repeating: nil)
        }

        @inlinable
        mutating func run(
            from source: Int,
            onDiscovery: (Int, Int) -> Void,
            onNextLevelEdge: (Int, Int) -> Void = { _, _ in }
        ) {
            order.removeAll(keepingCapacity: true)
            breadthFirstDistances(
                fromAnyOf: CollectionOfOne(source),
                storingIn: &distances,
                entries: { rows.neighbors[rows.offsets[$0] ..< rows.offsets[$0 + 1]] },
                project: { $0 },
                cancellation: cancellation,
                onDiscovery: { vertex, distance in
                    order.append(vertex)
                    onDiscovery(vertex, distance)
                },
                onNextLevelEdge: onNextLevelEdge
            )
            distances[source] = nil
            for vertex in order { distances[vertex] = nil }
        }
    }
#endif
