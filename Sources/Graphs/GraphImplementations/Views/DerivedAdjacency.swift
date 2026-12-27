#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension ComplementGraphView: AdjacencyGraph {
        /// Lists missing destinations in vertex order, skipping the source.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension StateExpandedGraphView: AdjacencyGraph {
        /// Yields the arrival vertex and state for each permitted step.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension CartesianProductGraph: AdjacencyGraph {
        /// Lists the destination of each move in one factor.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension TensorProductGraph: AdjacencyGraph {
        /// Lists the destination of each simultaneous move in both factors.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension StrongProductGraph: AdjacencyGraph {
        /// Lists the destination of each individual or simultaneous move.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension LexicographicProductGraph: AdjacencyGraph {
        /// Lists the destination of each move between or within copies of the right graph.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }
#endif
