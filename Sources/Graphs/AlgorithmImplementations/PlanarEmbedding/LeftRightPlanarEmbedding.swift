#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// Computes a planar embedding using the Left-Right planarity test
    /// (de Fraysseix-Rosenstiehl; Brandes 2009).
    ///
    /// On a planar graph it returns a combinatorial embedding (rotation system); on a non-planar
    /// graph it returns a Kuratowski subgraph certificate (a K5 or K3,3 subdivision).
    public struct LeftRightPlanarEmbedding<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>: PlanarEmbeddingAlgorithm, Sendable
    where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor

        /// An event emitted while computing a planar embedding.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// Embedding computation started.
            case started
            /// A planar embedding was produced.
            case planarFound(PlanarEmbedding<Vertex>)
            /// A non-planarity certificate was produced.
            case nonPlanarFound(KuratowskiSubgraph<Vertex>)
        }

        /// Typed selectors for planar-embedding events.
        public enum EventCases {
            /// Selects computation start.
            public static var started: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .started = $0 else { return nil }
                    return ()
                }
            }

            /// Selects planar embeddings.
            public static var planarFound: AlgorithmEventCase<Event, PlanarEmbedding<Vertex>> {
                .init {
                    guard case .planarFound(let embedding) = $0 else { return nil }
                    return embedding
                }
            }

            /// Selects non-planarity certificates.
            public static var nonPlanarFound: AlgorithmEventCase<Event, KuratowskiSubgraph<Vertex>> {
                .init {
                    guard case .nonPlanarFound(let certificate) = $0 else { return nil }
                    return certificate
                }
            }
        }

        /// Creates a new Left-Right planar embedding algorithm.
        @inlinable
        public init() {}

        /// Computes a planar embedding of the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to embed.
        ///   - observation: An optional observation of algorithm progress.
        /// - Returns: The planar embedding result.
        @inlinable
        public func planarEmbedding(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> PlanarEmbeddingResult<Vertex> {
            var result: PlanarEmbeddingResult<Vertex>?
            _ = Self.rotation(in: graph, observation: observation) { result = $0 }
            // The nonoptional protocol has no cancellation case. The enclosing
            // withTaskCancellation throws and no result is sent to observers.
            return result ?? .planar(PlanarEmbedding(rotationSystem: [:]))
        }

        @inlinable
        static func rotation(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?,
            result: ((PlanarEmbeddingResult<Vertex>) -> Void)? = nil
        ) -> (vertices: [Vertex], neighbors: [[Int]])? {
            guard !graph.hasRunOut else { return nil }
            guard let observation else { return PlanarityCore.rotation(graph, reportingTo: result) }
            observation.receive(.started)
            return PlanarityCore.rotation(graph) { value in
                result?(value)
                switch value {
                    case .planar(let embedding): observation.receive(.planarFound(embedding))
                    case .nonPlanar(let certificate): observation.receive(.nonPlanarFound(certificate))
                }
            }
        }
    }

    extension LeftRightPlanarEmbedding.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    extension PlanarEmbeddingAlgorithm {
        /// Creates a Left-Right planar embedding algorithm.
        ///
        /// - Returns: A new Left-Right planar embedding algorithm.
        @inlinable
        public static func leftRight<Graph>() -> Self where Self == LeftRightPlanarEmbedding<Graph> {
            .init()
        }
    }
#endif
