#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    // An edge list misses isolated vertices. Explain the missing input when a
    // caller types an operation that is absent from completion.
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @available(*, unavailable, message: "Supply all vertices, including isolates, through VertexListGraph to compute an embedding.")
        public func planarEmbedding() -> PlanarEmbeddingResult<VertexDescriptor> { fatalError("unavailable") }

        @available(*, unavailable, message: "Supply all vertices, including isolates, through VertexListGraph to draw the graph.")
        public func planarDrawing() -> PlanarDrawing<VertexDescriptor>? { fatalError("unavailable") }

        @available(*, unavailable, message: "isPlanar() requires EdgeListGraph. With VertexListGraph, use 'planarEmbedding().isPlanar'.")
        public func isPlanar() -> Bool { fatalError("unavailable") }
    }
#endif
