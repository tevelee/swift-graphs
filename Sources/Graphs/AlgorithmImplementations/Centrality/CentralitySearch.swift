#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    extension VertexListGraph where VertexDescriptor: Hashable {
        // Scores, observations and row offsets all use the same first-encounter order.
        @usableFromInline
        func centralityIndex() -> DescriptorIndex<VertexDescriptor> {
            let cancellation = GraphCancellation(Self.self)
            guard cancellation.enabled else { return vertexIndex() }
            var descriptors: OrderedSet<VertexDescriptor> = []
            cancellation.forEach(vertices()) { descriptors.append($0) }
            return DescriptorIndex(descriptors: descriptors)
        }
    }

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
        init<G: IncidenceGraph>(_ graph: G, index: DescriptorIndex<G.VertexDescriptor>) where G.VertexDescriptor: Hashable {
            let vertices = index.descriptors
            var starts = [0]
            starts.reserveCapacity(vertices.count + 1)
            let cancellation = GraphCancellation(G.self)
            var targets: [Int] = []
            for vertex in vertices {
                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    if cancellation.hasRunOut { break }
                    guard let target = graph.destination(of: edge) else { continue }
                    if cancellation.hasRunOut { break }
                    if let position = index[target] { targets.append(position) }
                }
                starts.append(targets.count)
            }
            offsets = starts
            neighbors = targets
        }
    }

    @usableFromInline
    struct CentralitySearch {
        @usableFromInline var rows: CentralityRows
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline var distances: IndexedPropertyMap<Int, Int?>
        @usableFromInline var order: [Int] = []

        @inlinable
        init<G: IncidenceGraph>(_ graph: G, index: DescriptorIndex<G.VertexDescriptor>) where G.VertexDescriptor: Hashable {
            rows = CentralityRows(graph, index: index)
            cancellation = GraphCancellation(G.self)
            distances = .indexed(count: index.descriptors.count, repeating: nil)
        }

        /// The same search with storage of its own, for one core.
        @usableFromInline
        func separateCopy() -> Self {
            var copy = self
            copy.rows = CentralityRows(offsets: rows.offsets.separateCopy(), neighbors: rows.neighbors.separateCopy())
            return copy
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
                    return !cancellation.hasRunOut
                },
                onNextLevelEdge: { from, to in
                    guard !cancellation.hasRunOut else { return false }
                    onNextLevelEdge(from, to)
                    return !cancellation.hasRunOut
                }
            )
            distances[source] = nil
            for vertex in order { distances[vertex] = nil }
        }
    }
#endif
