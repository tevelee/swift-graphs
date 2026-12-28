#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension OreProperty {
        /// An event emitted while checking Ore's condition.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The graph has too few vertices for the theorem.
            case insufficientVertexCount(Int)
            /// The graph's vertex count is about to be used.
            case vertexCountChecked(Int)
            /// A vertex pair was checked for adjacency: whether arcs join it in both directions.
            case vertexPairChecked(Graph.VertexDescriptor, Graph.VertexDescriptor, adjacent: Bool)
            /// The arc from the first vertex to the second is missing, and the first's distinct successors
            /// plus the second's distinct predecessors were counted.
            case degreeSumChecked(Graph.VertexDescriptor, Graph.VertexDescriptor, sum: Int, required: Int)
            /// A missing arc's degree sum fell short of the vertex count.
            case degreeSumTooLow(Graph.VertexDescriptor, Graph.VertexDescriptor, sum: Int, required: Int)
        }

        /// Typed selectors for Ore-condition events.
        public enum EventCases {
            /// Selects insufficient vertex counts.
            public static var insufficientVertexCount: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .insufficientVertexCount(let count) = $0 else { return nil }
                    return count
                }
            }

            /// Selects vertex-count checks.
            public static var vertexCountChecked: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .vertexCountChecked(let count) = $0 else { return nil }
                    return count
                }
            }

            /// Selects adjacency checks.
            public static var vertexPairChecked: AlgorithmEventCase<Event, (Graph.VertexDescriptor, Graph.VertexDescriptor, adjacent: Bool)> {
                .init {
                    guard case .vertexPairChecked(let first, let second, let adjacent) = $0 else { return nil }
                    return (first, second, adjacent)
                }
            }

            /// Selects degree-sum checks.
            public static var degreeSumChecked: AlgorithmEventCase<Event, (Graph.VertexDescriptor, Graph.VertexDescriptor, sum: Int, required: Int)> {
                .init {
                    guard case .degreeSumChecked(let first, let second, let sum, let required) = $0 else { return nil }
                    return (first, second, sum, required)
                }
            }

            /// Selects failed degree-sum checks.
            public static var degreeSumTooLow: AlgorithmEventCase<Event, (Graph.VertexDescriptor, Graph.VertexDescriptor, sum: Int, required: Int)> {
                .init {
                    guard case .degreeSumTooLow(let first, let second, let sum, let required) = $0 else { return nil }
                    return (first, second, sum, required)
                }
            }
        }
    }

    extension OreProperty.Event: Sendable where Graph.VertexDescriptor: Sendable {}
#endif
