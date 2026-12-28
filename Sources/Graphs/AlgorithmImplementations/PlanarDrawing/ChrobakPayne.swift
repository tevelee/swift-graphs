#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// Computes a straight-line planar grid drawing using the Chrobak-Payne algorithm
    /// (a linear-time refinement of de Fraysseix-Pach-Pollack's shift method).
    ///
    /// The graph is embedded (Left-Right test), its embedding is triangulated, a canonical
    /// ordering is computed, and vertices are placed by the shift method on an integer grid of
    /// size at most `(2n - 4) x (n - 2)`. Returns `nil` for non-planar graphs.
    public struct ChrobakPayne<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>: PlanarDrawingAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor

        /// An event emitted while computing a planar drawing.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// Drawing computation started.
            case started
            /// A drawing was produced.
            case drawingFound(PlanarDrawing<Vertex>)
            /// The graph was found to be non-planar.
            case nonPlanarFound
        }

        /// Typed selectors for planar-drawing events.
        public enum EventCases {
            /// Selects computation start.
            public static var started: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .started = $0 else { return nil }
                    return ()
                }
            }

            /// Selects produced drawings.
            public static var drawingFound: AlgorithmEventCase<Event, PlanarDrawing<Vertex>> {
                .init {
                    guard case .drawingFound(let drawing) = $0 else { return nil }
                    return drawing
                }
            }

            /// Selects non-planar results.
            public static var nonPlanarFound: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .nonPlanarFound = $0 else { return nil }
                    return ()
                }
            }
        }

        @usableFromInline
        enum DrawingSource {
            case leftRight((Graph) -> PlanarDrawing<Vertex>?)
            case custom((Graph) -> PlanarEmbeddingResult<Vertex>)
        }

        @usableFromInline
        var source: DrawingSource

        /// Obtains the rotation system from this strategy instead of embedding internally.
        /// A malformed rotation, a rotation of positive genus or one that does not match the
        /// graph's simple undirected projection returns `nil` without a drawing result event.
        /// Only a nonplanar result from the embedding strategy produces `.nonPlanarFound`.
        /// The built-in Left-Right strategy shares the drawing's single input pass.
        /// Custom strategies that read graph listings need repeatable listings for validation.
        @inlinable
        public func embedding(using strategy: some PlanarEmbeddingAlgorithm<Graph>) -> Self {
            var copy = self
            if let source = strategy as? any LeftRightDrawingSource, let draw = source.drawing(for: Graph.self) {
                copy.source = .leftRight(draw)
                return copy
            }
            copy.source = .custom { $0.planarEmbedding(using: strategy) }
            return copy
        }

        /// Creates a new Chrobak-Payne planar drawing algorithm.
        @inlinable
        public init() {
            source = .leftRight { PlanarityCore.drawing($0) }
        }

        /// Computes a straight-line planar drawing of the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to draw.
        ///   - observation: An optional observation of algorithm progress.
        /// - Returns: The drawing, or `nil` for a nonplanar graph or a rejected embedding.
        @inlinable
        public func planarDrawing(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> PlanarDrawing<Vertex>? {
            guard !graph.hasRunOut else { return nil }
            observation?.receive(.started)
            guard !graph.hasRunOut else { return nil }
            let drawing: PlanarDrawing<Vertex>?
            switch source {
                case .leftRight(let draw):
                    drawing = draw(graph)
                case .custom(let embed):
                    switch embed(graph) {
                        case .nonPlanar:
                            drawing = nil
                        case .planar(let embedding):
                            guard
                                !graph.hasRunOut,
                                let indexed = PlanarityCore.indexed(graph),
                                let validated = embedding.drawing(vertices: indexed.vertices, adjacency: indexed.adjacency)
                            else { return nil }
                            drawing = validated
                    }
            }
            guard !graph.hasRunOut else { return nil }
            guard let drawing else {
                observation?.receive(.nonPlanarFound)
                return nil
            }
            observation?.receive(.drawingFound(drawing))
            return graph.hasRunOut ? nil : drawing
        }
    }

    extension ChrobakPayne.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    extension PlanarDrawingAlgorithm {
        /// Creates a Chrobak-Payne straight-line planar drawing algorithm.
        ///
        /// - Returns: A new Chrobak-Payne planar drawing algorithm.
        @inlinable
        public static func chrobakPayne<Graph>() -> Self where Self == ChrobakPayne<Graph> {
            .init()
        }

        /// Creates a straight-line planar drawing algorithm (Chrobak-Payne).
        ///
        /// - Returns: A new Chrobak-Payne planar drawing algorithm.
        @inlinable
        public static func straightLine<Graph>() -> Self where Self == ChrobakPayne<Graph> {
            .init()
        }
    }

    /// Only a built-in embedding can vouch for the graph that produced its rotation.
    /// Preserve attached handlers through any number of observation wrappers.
    @usableFromInline
    protocol LeftRightDrawingSource: AlgorithmObserving {
        var embeddingObservation: AlgorithmObservation<Event>? { get }
    }

    extension LeftRightPlanarEmbedding: LeftRightDrawingSource {
        @inlinable
        var embeddingObservation: AlgorithmObservation<Event>? { nil }
    }

    extension ObservedAlgorithm: LeftRightDrawingSource where Base: LeftRightDrawingSource {
        @inlinable
        var embeddingObservation: AlgorithmObservation<Event>? {
            base.embeddingObservation?.followed(by: observation) ?? observation
        }
    }

    extension LeftRightDrawingSource {
        @inlinable
        func drawing<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(
            for _: G.Type
        ) -> ((G) -> PlanarDrawing<G.VertexDescriptor>?)? where G.VertexDescriptor: Hashable {
            guard let embeddingObservation else { return { PlanarityCore.drawing($0) } }
            // Open the strategy without a constrained existential cast on older runtimes.
            guard let handler = embeddingObservation as? AlgorithmObservation<LeftRightPlanarEmbedding<G>.Event> else { return nil }
            return { PlanarityCore.drawing($0, observation: handler) }
        }
    }
#endif
