#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Weisfeiler-Lehman algorithm for graph isomorphism.
    /// Refines vertex classes using outgoing neighbors, then searches for an exact mapping within the classes.
    public struct WeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// A vertex and its label.
        public struct VertexLabel {
            /// The labeled vertex.
            public let vertex: Vertex
            /// The label. Equal labels mark vertices that the refinement cannot tell apart.
            public let label: Int

            @inlinable
            init(vertex: Vertex, label: Int) {
                self.vertex = vertex
                self.label = label
            }
        }

        /// The labels after a round.
        public struct Iteration {
            /// The number of the round, starting from 1.
            public let number: Int
            /// The new label of each vertex.
            public let labels: [Vertex: Int]

            @inlinable
            init(number: Int, labels: [Vertex: Int]) {
                self.number = number
                self.labels = labels
            }
        }

        /// An event emitted while Weisfeiler-Lehman refinement runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex is about to combine its label with those of its neighbors.
            case vertexExamined(Vertex)
            /// An edge contributes the label of its other endpoint to the examined vertex.
            case edgeExamined(Edge)
            /// A vertex received a label. The first labels come from the degrees.
            case vertexLabeled(VertexLabel)
            /// Every vertex of one graph has a new label. Each round sends this for the first graph and then for the second.
            case iterationCompleted(Iteration)
            /// Another round would not tell more vertices apart. Sent for the first graph and then for the second.
            case labelsStabilized([Vertex: Int])
        }

        /// Selects one kind of event, as in `.observing(.vertexExamined)`.
        public enum EventCases {
            /// Selects vertices as they get a new label.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects edges that contribute a label.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects labels as they are assigned.
            public static var vertexLabeled: AlgorithmEventCase<Event, VertexLabel> {
                .init {
                    guard case .vertexLabeled(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the labels of one graph after each round.
            public static var iterationCompleted: AlgorithmEventCase<Event, Iteration> {
                .init {
                    guard case .iterationCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the final labels of each graph.
            public static var labelsStabilized: AlgorithmEventCase<Event, [Vertex: Int]> {
                .init {
                    guard case .labelsStabilized(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline var rules = IsomorphismRules<Graph>()

        /// Requires every mapped pair of vertices to satisfy this predicate.
        @inlinable
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.rules.vertex = rules.combining(rules.vertex, with: match)
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
        @inlinable
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.rules.edge = rules.combining(rules.edge, with: match)
            return copy
        }

        @usableFromInline
        let maxIterations: Int

        /// Creates the strategy.
        /// - Parameter maxIterations: The most rounds of refinement before the search for an exact mapping.
        @inlinable
        public init(maxIterations: Int = 10) {
            self.maxIterations = maxIterations
        }

        /// Refines labels with both incoming and outgoing neighbors, keeping the iteration limit.
        @inlinable
        public func includingIncomingEdges() -> EnhancedWeisfeilerLehman<Graph> {
            var enhanced = EnhancedWeisfeilerLehman<Graph>(maxIterations: maxIterations)
            enhanced.rules = rules
            return enhanced
        }

        /// Whether the graphs have an exact mapping between them.
        @inlinable
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> Bool {
            return findIsomorphism(graph1, graph2, observation: observation) != nil
        }

        /// Finds an exact mapping from the vertices of `graph1` to those of `graph2`, or `nil` when there is none.
        @inlinable
        public func findIsomorphism(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Vertex: Vertex]? {
            return IsomorphismSearch<Graph>.find(graph1, graph2, rules: rules, iterations: maxIterations, refinementObservation: observation)
        }
    }

    extension WeisfeilerLehman.VertexLabel: Sendable where Graph.VertexDescriptor: Sendable {}
    extension WeisfeilerLehman.Iteration: Sendable where Graph.VertexDescriptor: Sendable {}
    extension WeisfeilerLehman.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    // MARK: - Bidirectional Weisfeiler-Lehman refinement

    /// Refines vertex classes using incoming and outgoing neighbors before searching for an exact mapping.
    public struct EnhancedWeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// A vertex and its label.
        public struct VertexLabel {
            /// The labeled vertex.
            public let vertex: Vertex
            /// The label. Equal labels mark vertices that the refinement cannot tell apart.
            public let label: Int

            @inlinable
            init(vertex: Vertex, label: Int) {
                self.vertex = vertex
                self.label = label
            }
        }

        /// The labels after a round.
        public struct Iteration {
            /// The number of the round, starting from 1.
            public let number: Int
            /// The new label of each vertex.
            public let labels: [Vertex: Int]

            @inlinable
            init(number: Int, labels: [Vertex: Int]) {
                self.number = number
                self.labels = labels
            }
        }

        /// An event emitted while Weisfeiler-Lehman refinement runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex is about to combine its label with those of its neighbors.
            case vertexExamined(Vertex)
            /// An edge contributes the label of its other endpoint to the examined vertex.
            case edgeExamined(Edge)
            /// A vertex received a label. The first labels come from the degrees.
            case vertexLabeled(VertexLabel)
            /// Every vertex of one graph has a new label. Each round sends this for the first graph and then for the second.
            case iterationCompleted(Iteration)
            /// Another round would not tell more vertices apart. Sent for the first graph and then for the second.
            case labelsStabilized([Vertex: Int])
        }

        /// Selects one kind of event, as in `.observing(.vertexExamined)`.
        public enum EventCases {
            /// Selects vertices as they get a new label.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects edges that contribute a label.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects labels as they are assigned.
            public static var vertexLabeled: AlgorithmEventCase<Event, VertexLabel> {
                .init {
                    guard case .vertexLabeled(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the labels of one graph after each round.
            public static var iterationCompleted: AlgorithmEventCase<Event, Iteration> {
                .init {
                    guard case .iterationCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the final labels of each graph.
            public static var labelsStabilized: AlgorithmEventCase<Event, [Vertex: Int]> {
                .init {
                    guard case .labelsStabilized(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline var rules = IsomorphismRules<Graph>()

        /// Requires every mapped pair of vertices to satisfy this predicate.
        @inlinable
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.rules.vertex = rules.combining(rules.vertex, with: match)
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
        @inlinable
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.rules.edge = rules.combining(rules.edge, with: match)
            return copy
        }

        @usableFromInline
        let maxIterations: Int

        /// Creates the strategy.
        /// - Parameter maxIterations: The most rounds of refinement before the search for an exact mapping.
        @inlinable
        public init(maxIterations: Int = 10) {
            self.maxIterations = maxIterations
        }

        /// Whether the graphs have an exact mapping between them.
        @inlinable
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> Bool {
            return findIsomorphism(graph1, graph2, observation: observation) != nil
        }

        /// Finds an exact mapping from the vertices of `graph1` to those of `graph2`, or `nil` when there is none.
        @inlinable
        public func findIsomorphism(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Vertex: Vertex]? {
            let refinementObservation = observation.map { downstream in
                AlgorithmObservation<WeisfeilerLehman<Graph>.Event> { event in
                    switch event {
                        case .vertexExamined(let vertex): downstream.receive(.vertexExamined(vertex))
                        case .edgeExamined(let edge): downstream.receive(.edgeExamined(edge))
                        case .vertexLabeled(let value):
                            downstream.receive(.vertexLabeled(.init(vertex: value.vertex, label: value.label)))
                        case .iterationCompleted(let value):
                            downstream.receive(.iterationCompleted(.init(number: value.number, labels: value.labels)))
                        case .labelsStabilized(let labels): downstream.receive(.labelsStabilized(labels))
                    }
                }
            }
            return IsomorphismSearch<Graph>.find(
                graph1,
                graph2,
                rules: rules,
                iterations: maxIterations,
                includeIncoming: true,
                refinementObservation: refinementObservation
            )
        }
    }

    extension EnhancedWeisfeilerLehman.VertexLabel: Sendable where Graph.VertexDescriptor: Sendable {}
    extension EnhancedWeisfeilerLehman.Iteration: Sendable where Graph.VertexDescriptor: Sendable {}
    extension EnhancedWeisfeilerLehman.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    extension WeisfeilerLehman: AlgorithmObserving {}
    extension EnhancedWeisfeilerLehman: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension WeisfeilerLehman.Event: VertexExaminedEvent, EdgeExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }

    extension EnhancedWeisfeilerLehman.Event: VertexExaminedEvent, EdgeExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
