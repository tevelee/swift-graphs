#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// Left-Right Planarity Test algorithm for planar graph detection.
    /// Tests whether the underlying simple graph admits a planar embedding.
    public struct LeftRightPlanarProperty<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
        /// The vertices of the checked graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edges of the checked graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted by the Left-Right planarity check.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// Embedding computation started.
            case embeddingStarted
            /// Embedding succeeded.
            case embeddingSucceeded
            /// Embedding failed.
            case embeddingFailed
        }

        /// Typed selectors for Left-Right planarity events.
        public enum EventCases {
            /// Selects embedding starts.
            public static var embeddingStarted: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .embeddingStarted = $0 else { return nil }
                    return ()
                }
            }

            /// Selects successful embeddings.
            public static var embeddingSucceeded: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .embeddingSucceeded = $0 else { return nil }
                    return ()
                }
            }

            /// Selects failed embeddings.
            public static var embeddingFailed: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .embeddingFailed = $0 else { return nil }
                    return ()
                }
            }
        }

        /// Creates a new Left-Right planar property algorithm.
        @inlinable
        public init() {}

        /// Checks if the graph is planar using the Left-Right planarity test.
        ///
        /// This is a genuinely correct, linear-time implementation (de Fraysseix–Rosenstiehl;
        /// Brandes 2009): the decision is delegated to the shared `PlanarityCore` engine, which
        /// also backs `planarEmbedding(...)`.
        ///
        /// - Parameters:
        ///   - graph: The graph to check
        ///   - observation: An optional observation of algorithm progress.
        /// - Returns: `true` if the graph is planar, `false` otherwise
        @inlinable
        public func isPlanar(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            // Graphs on four or fewer vertices are always planar; embedding
            // events only fire once the real test runs (matching prior observable behavior).
            let input = PlanarityCore.Input(graph)
            guard !graph.hasRunOut else { return false }
            guard input.count > 4 else { return true }
            observation?.receive(.embeddingStarted)
            let planar = PlanarityCore.decision(input).isPlanar
            guard !graph.hasRunOut else { return false }
            if planar {
                observation?.receive(.embeddingSucceeded)
            } else {
                observation?.receive(.embeddingFailed)
            }
            return planar && !graph.hasRunOut
        }
    }

    extension LeftRightPlanarProperty.Event: Sendable {}
#endif
