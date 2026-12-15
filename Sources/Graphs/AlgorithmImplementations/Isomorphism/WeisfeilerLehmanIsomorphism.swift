#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Weisfeiler-Lehman algorithm for graph isomorphism.
    /// Refines vertex classes using outgoing neighbors, then searches for an exact mapping within the classes.
    public struct WeisfeilerLehmanIsomorphism<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public struct VertexLabel {
            public let vertex: Vertex
            public let label: Int

            @inlinable
            public init(vertex: Vertex, label: Int) {
                self.vertex = vertex
                self.label = label
            }
        }

        public struct Iteration {
            public let number: Int
            public let labels: [Vertex: Int]

            @inlinable
            public init(number: Int, labels: [Vertex: Int]) {
                self.number = number
                self.labels = labels
            }
        }

        public enum Event {
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case vertexLabeled(VertexLabel)
            case iterationCompleted(Iteration)
            case labelsStabilized([Vertex: Int])
        }

        public enum EventCases {
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexLabeled: AlgorithmEventCase<Event, VertexLabel> {
                .init {
                    guard case .vertexLabeled(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var iterationCompleted: AlgorithmEventCase<Event, Iteration> {
                .init {
                    guard case .iterationCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var labelsStabilized: AlgorithmEventCase<Event, [Vertex: Int]> {
                .init {
                    guard case .labelsStabilized(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline var rules = IsomorphismRules<Graph>()

        /// Requires every mapped pair of vertices to satisfy this predicate.
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.rules.vertex = { [previous = rules.vertex] a, b in (previous?(a, b) ?? true) && match(a, b) }
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.rules.edge = { [previous = rules.edge] a, b in (previous?(a, b) ?? true) && match(a, b) }
            return copy
        }

        @usableFromInline
        let maxIterations: Int

        @inlinable
        public init(maxIterations: Int = 10) {
            self.maxIterations = maxIterations
        }

        /// Refines labels with both incoming and outgoing neighbors, keeping the iteration limit.
        public func includingIncomingEdges() -> EnhancedWeisfeilerLehmanIsomorphism<Graph> {
            var enhanced = EnhancedWeisfeilerLehmanIsomorphism<Graph>(maxIterations: maxIterations)
            enhanced.rules = rules
            return enhanced
        }

        @inlinable
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> Bool {
            return findIsomorphism(graph1, graph2, observation: observation) != nil
        }

        @inlinable
        public func findIsomorphism(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Vertex: Vertex]? {
            guard IsomorphismSearch<Graph>.sameSize(graph1, graph2) else { return nil }
            return IsomorphismSearch<Graph>.find(graph1, graph2, rules: rules, iterations: maxIterations, refinementObservation: observation)
        }
    }

    // MARK: - Bidirectional Weisfeiler-Lehman refinement

    /// Refines vertex classes using incoming and outgoing neighbors before searching for an exact mapping.
    public struct EnhancedWeisfeilerLehmanIsomorphism<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
        public typealias Vertex = Graph.VertexDescriptor
        public typealias Edge = Graph.EdgeDescriptor

        public struct VertexLabel {
            public let vertex: Vertex
            public let label: Int

            @inlinable
            public init(vertex: Vertex, label: Int) {
                self.vertex = vertex
                self.label = label
            }
        }

        public struct Iteration {
            public let number: Int
            public let labels: [Vertex: Int]

            @inlinable
            public init(number: Int, labels: [Vertex: Int]) {
                self.number = number
                self.labels = labels
            }
        }

        public enum Event {
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case vertexLabeled(VertexLabel)
            case iterationCompleted(Iteration)
            case labelsStabilized([Vertex: Int])
        }

        public enum EventCases {
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexLabeled: AlgorithmEventCase<Event, VertexLabel> {
                .init {
                    guard case .vertexLabeled(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var iterationCompleted: AlgorithmEventCase<Event, Iteration> {
                .init {
                    guard case .iterationCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var labelsStabilized: AlgorithmEventCase<Event, [Vertex: Int]> {
                .init {
                    guard case .labelsStabilized(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline var rules = IsomorphismRules<Graph>()

        /// Requires every mapped pair of vertices to satisfy this predicate.
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.rules.vertex = { [previous = rules.vertex] a, b in (previous?(a, b) ?? true) && match(a, b) }
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.rules.edge = { [previous = rules.edge] a, b in (previous?(a, b) ?? true) && match(a, b) }
            return copy
        }

        @usableFromInline
        let maxIterations: Int

        @inlinable
        public init(maxIterations: Int = 10) {
            self.maxIterations = maxIterations
        }

        @inlinable
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> Bool {
            return findIsomorphism(graph1, graph2, observation: observation) != nil
        }

        @inlinable
        public func findIsomorphism(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Vertex: Vertex]? {
            guard IsomorphismSearch<Graph>.sameSize(graph1, graph2) else { return nil }
            let refinementObservation = observation.map { downstream in
                AlgorithmObservation<WeisfeilerLehmanIsomorphism<Graph>.Event> { event in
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

    extension WeisfeilerLehmanIsomorphism: AlgorithmObserving {}
    extension EnhancedWeisfeilerLehmanIsomorphism: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension WeisfeilerLehmanIsomorphism.Event: VertexExaminedEvent, EdgeExaminedEvent {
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

    extension EnhancedWeisfeilerLehmanIsomorphism.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
