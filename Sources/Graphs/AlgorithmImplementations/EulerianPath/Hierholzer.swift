#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
#endif
extension Hierholzer {
    /// An event emitted while finding an Eulerian path.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A vertex is about to be examined.
        case vertexExamined(Graph.VertexDescriptor)
        /// An edge is about to be examined.
        case edgeExamined(Graph.EdgeDescriptor)
        /// A vertex was added to the final path.
        case vertexAddedToPath(Graph.VertexDescriptor)
        /// An edge was added to the final path.
        case edgeAddedToPath(Graph.EdgeDescriptor)
        /// The algorithm backtracked from a vertex.
        case vertexBacktracked(Graph.VertexDescriptor)
    }

    /// Typed selectors for Hierholzer events.
    public enum EventCases {
        /// Selects examined vertices.
        public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .vertexExamined
        }

        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Graph.EdgeDescriptor> {
            .edgeExamined
        }

        /// Selects vertices added to the path.
        public static var vertexAddedToPath: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .init {
                guard case .vertexAddedToPath(let vertex) = $0 else { return nil }
                return vertex
            }
        }

        /// Selects edges added to the path.
        public static var edgeAddedToPath: AlgorithmEventCase<Event, Graph.EdgeDescriptor> {
            .init {
                guard case .edgeAddedToPath(let edge) = $0 else { return nil }
                return edge
            }
        }

        /// Selects backtracked vertices.
        public static var vertexBacktracked: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .init {
                guard case .vertexBacktracked(let vertex) = $0 else { return nil }
                return vertex
            }
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    /// Hierholzer's algorithm for finding Eulerian paths and cycles.
    ///
    /// Hierholzer's algorithm finds an Eulerian path or cycle in a graph by building
    /// the path incrementally and backtracking when necessary. It works by starting
    /// from a vertex and following edges until no more edges are available, then
    /// backtracking to find unused edges.
    ///
    /// - Complexity: O(V + E) time and space for adjacency-list graphs
    public struct Hierholzer<Graph: BidirectionalGraph & VertexListGraph>: Sendable
    where Graph.VertexDescriptor: Hashable {

        /// Creates a new Hierholzer algorithm instance.
        @inlinable
        public init() {}

        /// Finds an Eulerian path in the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to find the Eulerian path in.
        ///   - observation: An optional observation of algorithm progress.
        /// - Returns: An Eulerian path, if one exists.
        @inlinable
        public func eulerianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            trail(in: graph, closed: false, observation: observation)
        }

        /// Finds an Eulerian cycle in the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to find the Eulerian cycle in.
        ///   - observation: An optional observation of algorithm progress.
        /// - Returns: An Eulerian cycle, if one exists.
        @inlinable
        public func eulerianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            trail(in: graph, closed: true, observation: observation)
        }

        @inlinable
        func trail(
            in graph: Graph,
            closed: Bool,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            guard let pass = EulerianPass(graph, closed: closed, recordingVertices: observation != nil) else { return nil }
            if Graph.self is any StoredIncidences.Type {
                return follow(pass, rows: graph, observation: observation)
            }
            return follow(pass, rows: pass, observation: observation)
        }

        @inlinable
        func follow<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor>>(
            _ pass: EulerianPass<Graph>,
            rows: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            let graph = pass.base
            let cancellation = GraphCancellation(Graph.self)
            let endpoints = pass.endpoints
            let start = endpoints.start
            guard endpoints.edgeCount > 0 else {
                return GraphPath(source: start, destination: start, vertices: [start], edges: [])
            }

            // Advance each incidence iterator in place to preserve the graph's edge order.
            var cursors: [Graph.VertexDescriptor: Rows.OutgoingEdges.Iterator] = [:]
            cursors.reserveCapacity(endpoints.incidentVertexCount)
            if let observation {
                cancellation.forEach(pass.listing) { observation.receive(.vertexExamined($0)) }
                guard !cancellation.hasRunOut else { return nil }
            }

            let accept = graph.unusedUndirectedEdgeFilter()
            var stack: [(vertex: Graph.VertexDescriptor, incoming: Graph.EdgeDescriptor?)] = [(start, nil)]
            var vertices: [Graph.VertexDescriptor] = []
            var edges: [Graph.EdgeDescriptor] = []
            stack.reserveCapacity(endpoints.edgeCount + 1)
            vertices.reserveCapacity(endpoints.edgeCount + 1)
            edges.reserveCapacity(endpoints.edgeCount)
            observation?.receive(.vertexExamined(start))

            while let current = stack.last {
                guard !cancellation.hasRunOut else { return nil }
                if let edge = cursors[current.vertex, default: rows.outgoingEdges(of: current.vertex).makeIterator()].next() {
                    guard accept?(edge) != false else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut, let next = graph.destination(of: edge), !cancellation.hasRunOut else { return nil }
                    stack.append((next, edge))
                    observation?.receive(.vertexExamined(next))
                } else {
                    stack.removeLast()
                    vertices.append(current.vertex)
                    if let edge = current.incoming { edges.append(edge) }
                    observation?.receive(.vertexAddedToPath(current.vertex))
                    guard !cancellation.hasRunOut else { return nil }
                    observation?.receive(.vertexBacktracked(current.vertex))
                }
            }

            // Complete coverage proves connectivity without a separate traversal.
            guard !cancellation.hasRunOut, edges.count == endpoints.edgeCount, vertices.first == endpoints.end else { return nil }
            vertices.reverse()
            edges.reverse()
            if let observation {
                cancellation.forEach(edges) { observation.receive(.edgeAddedToPath($0)) }
                guard !cancellation.hasRunOut else { return nil }
            }
            return GraphPath(source: start, destination: endpoints.end, vertices: vertices, edges: edges)
        }
    }

    extension Hierholzer.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
#endif
extension Hierholzer.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
