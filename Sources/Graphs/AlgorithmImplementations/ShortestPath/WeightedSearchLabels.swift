#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HashTreeCollections

    /// A finite distance and its predecessor are established by the same relaxation.
    /// Snapshots share the unchanged branches of the label table.
    @usableFromInline
    struct WeightedSearchLabels<Vertex: Hashable, Edge, Weight>: PropertyMap {
        @usableFromInline var byVertex: TreeDictionary<Vertex, (distance: Weight, predecessor: Edge?)> = .init()

        @inlinable init() {}

        @inlinable func distance(to vertex: Vertex) -> Cost<Weight> {
            byVertex[vertex].map { .finite($0.distance) } ?? .infinite
        }

        @inlinable mutating func record(_ distance: Weight, at vertex: Vertex, via edge: Edge? = nil) {
            byVertex[vertex] = (distance, edge)
        }

        @inlinable subscript(vertex: Vertex) -> VertexPropertyValues {
            var properties = VertexPropertyValues()
            if let label = byVertex[vertex] {
                properties[DistanceProperty<Weight>.self] = .finite(label.distance)
                properties[PredecessorEdgeProperty<Edge>.self] = label.predecessor
            }
            return properties
        }
    }

    /// Public result initializers may supply their own property keys and map.
    @usableFromInline
    enum WeightedSearchSnapshot<Vertex: Hashable, Edge, Weight> {
        case labels(WeightedSearchLabels<Vertex, Edge, Weight>)
        case properties(any PropertyMap<Vertex, VertexPropertyValues>)

        @inlinable var propertyMap: any PropertyMap<Vertex, VertexPropertyValues> {
            switch self {
                case .labels(let labels): labels
                case .properties(let properties): properties
            }
        }

        @inlinable func distance(to vertex: Vertex, property: any VertexProperty<Cost<Weight>>.Type) -> Cost<Weight> {
            switch self {
                case .labels(let labels): labels.distance(to: vertex)
                case .properties(let properties): properties[vertex][property]
            }
        }

        @inlinable func predecessor(of vertex: Vertex, property: any VertexProperty<Edge?>.Type) -> Edge? {
            switch self {
                case .labels(let labels): labels.byVertex[vertex]?.predecessor
                case .properties(let properties): properties[vertex][property]
            }
        }
    }
#endif
