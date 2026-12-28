#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// Euler formula-based algorithm for planar graph detection.
    /// Applies Euler’s density bound to the underlying simple graph, then decides inconclusive cases with the Left–Right test.
    public struct EulerFormulaPlanarProperty<Graph: IncidenceGraph & EdgeListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
        /// The vertices of the checked graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edges of the checked graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted by the Euler-formula planarity checks.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The graph exceeded the planar edge bound. Without a vertex listing,
            /// the vertex count includes the distinct endpoints of non-loop edges.
            case eulerBoundViolated(vertices: Int, edges: Int, maximumEdges: Int)
            /// A Kuratowski obstruction was found.
            case kuratowskiObstructionFound(String)
        }

        /// Typed selectors for Euler-formula planarity events.
        public enum EventCases {
            /// Selects Euler-bound violations.
            public static var eulerBoundViolated: AlgorithmEventCase<Event, (vertices: Int, edges: Int, maximumEdges: Int)> {
                .init {
                    guard case .eulerBoundViolated(let vertices, let edges, let maximumEdges) = $0 else { return nil }
                    return (vertices, edges, maximumEdges)
                }
            }

            /// Selects Kuratowski obstructions.
            public static var kuratowskiObstructionFound: AlgorithmEventCase<Event, String> {
                .init {
                    guard case .kuratowskiObstructionFound(let reason) = $0 else { return nil }
                    return reason
                }
            }
        }

        /// Creates a new Euler formula planar property algorithm.
        @inlinable
        public init() {}

        /// Decides planarity without constructing a drawing or an obstruction certificate.
        @inlinable
        public func isPlanar(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            switch PlanarityCore.decision(graph, countAllEdgesOnViolation: observation != nil) {
                case .interrupted: return false
                case .planar:
                    return true
                case .densityViolation(let vertices, let edges, let maximum):
                    observation?.receive(.eulerBoundViolated(vertices: vertices, edges: edges, maximumEdges: maximum))
                case .nonplanar:
                    observation?.receive(.kuratowskiObstructionFound("The Left–Right test established nonplanarity"))
            }
            return false
        }
    }

    extension EulerFormulaPlanarProperty.Event: Sendable {}
#endif
