#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Index outgoing incidences once for repeated BFS. Keep parallel edges and discovery order.
    @usableFromInline
    struct CentralitySearch {
        @usableFromInline let offsets: [Int]
        @usableFromInline let neighbors: [Int]
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline var distances: IndexedPropertyMap<Int, Int?>
        @usableFromInline var order: [Int] = []

        @inlinable
        init<G: IncidenceGraph>(_ graph: G, vertices: [G.VertexDescriptor]) where G.VertexDescriptor: Hashable {
            let indices = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            var starts = [0]
            var targets: [Int] = []
            for vertex in vertices {
                if graph.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    if let target = graph.destination(of: edge), let index = indices[target] {
                        targets.append(index)
                    }
                }
                starts.append(targets.count)
            }
            offsets = starts
            neighbors = targets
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
                entries: { neighbors[offsets[$0] ..< offsets[$0 + 1]] },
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
