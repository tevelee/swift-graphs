#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension TarjanStronglyConnectedComponents {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Tarjan’s algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The search reached a vertex for the first time.
            case vertexDiscovered(Vertex)
            /// An edge is about to be followed or skipped.
            case edgeExamined(Edge)
            /// An edge led to a vertex on the active path.
            case backEdgeEncountered(Edge)
            /// An edge led to a finished vertex, in this component or an earlier one.
            case crossEdgeEncountered(Edge)
            /// Every edge of a vertex has been examined.
            case vertexFinished(Vertex)
            /// A component is complete, and this is the vertex where the search entered it.
            case componentStarted(Vertex)
            /// The vertices of a complete component. Sent right after `componentStarted`.
            case componentFinished([Vertex])
        }

        /// Selects one kind of event, as in `.observing(.vertexDiscovered)`.
        public enum EventCases {
            /// Selects vertices as the search discovers them.
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .vertexDiscovered
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects edges to the active path.
            public static var backEdgeEncountered: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .backEdgeEncountered(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects edges to finished vertices.
            public static var crossEdgeEncountered: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .crossEdgeEncountered(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects vertices as the search leaves them.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
            /// Selects the first vertex of each component.
            public static var componentStarted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .componentStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects complete components.
            public static var componentFinished: AlgorithmEventCase<Event, [Vertex]> {
                .componentFinished
            }
        }
    }

    extension TarjanStronglyConnectedComponents.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    /// One run of ``TarjanStronglyConnectedComponents`` over a graph.
    @usableFromInline
    struct TarjanRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = TarjanStronglyConnectedComponents<Graph>.Vertex
        @usableFromInline typealias Edge = TarjanStronglyConnectedComponents<Graph>.Edge
        @usableFromInline typealias Event = TarjanStronglyConnectedComponents<Graph>.Event

        /// A finished DFS vertex stays on the SCC stack until its component is assigned.
        @usableFromInline
        enum Visit {
            case active(index: Int)
            case finished(index: Int)
            case assigned
        }

        @usableFromInline
        struct Frame {
            @usableFromInline let vertex: Vertex
            @usableFromInline let index: Int
            @usableFromInline var lowLink: Int
            @usableFromInline var edges: Graph.OutgoingEdges.Iterator

            @inlinable
            init(vertex: Vertex, index: Int, edges: Graph.OutgoingEdges.Iterator) {
                self.vertex = vertex
                self.index = index
                self.lowLink = index
                self.edges = edges
            }
        }

        /// The graph to find SCCs in.
        @usableFromInline
        let graph: Graph

        /// Creates a new Tarjan's algorithm.
        ///
        /// - Parameter graph: The graph to find SCCs in
        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds strongly connected components using Tarjan's algorithm.
        ///
        /// - Parameter observation: An optional observation of the algorithm progress
        /// - Returns: The strongly connected components result
        @inlinable
        func stronglyConnectedComponents(
            observation: AlgorithmObservation<Event>? = nil
        ) -> StronglyConnectedComponentsResult<Vertex> {
            guard var traversal = Components(graph: graph, observation: observation) else { return .init(components: []) }
            var groups: [[Vertex]] = []
            while let group = traversal.next() { groups.append(group) }
            return .init(components: groups, cancellation: traversal.cancellation)
        }

        /// A concrete iterator keeps the DFS stacks local to the traversal. Only
        /// the public lazy sequence needs type erasure.
        @usableFromInline
        struct Components: IteratorProtocol, Sequence {
            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let graph: Graph
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline var visits: [Vertex: Visit]
            @usableFromInline var sccStack: [Vertex] = []
            @usableFromInline var frames: [Frame] = []
            @usableFromInline var roots: Graph.Vertices.Iterator

            @inlinable
            init?(graph: Graph, observation: AlgorithmObservation<Event>?) {
                guard !cancellation.hasRunOut else { return nil }
                self.graph = graph
                self.observation = observation
                let vertices = graph.vertices()
                guard !cancellation.hasRunOut else { return nil }
                roots = vertices.makeIterator()
                guard !cancellation.hasRunOut else { return nil }
                visits = Dictionary(minimumCapacity: vertices.underestimatedCount)
            }

            @inlinable
            mutating func discover(_ vertex: Vertex) {
                // Only unassigned vertices participate in low-link comparisons.
                // Their stack positions preserve discovery order, even after a
                // completed component frees its suffix for reuse.
                let index = sccStack.count
                visits[vertex] = .active(index: index)
                guard !cancellation.hasRunOut else { return }
                sccStack.append(vertex)
                observation?.receive(.vertexDiscovered(vertex))
                guard !cancellation.hasRunOut else { return }
                let row = graph.outgoingEdges(of: vertex)
                guard !cancellation.hasRunOut else { return }
                frames.append(Frame(vertex: vertex, index: index, edges: row.makeIterator()))
            }

            @inlinable
            mutating func next() -> [Vertex]? {
                next(onRoot: { _ in }, onCandidate: { _, _ in })
            }

            // Only DFS tree edges and edges into an assigned component can
            // cross the partition. All other targets are still on the SCC stack.
            @inlinable
            mutating func next(
                onRoot: (Vertex) -> Void,
                onCandidate: (Vertex, Edge) -> Void,
                onDescent: (Edge) -> Void = { _ in },
                onReturn: (Vertex, Vertex, Bool) -> Void = { _, _, _ in },
                onInternalEdge: (Vertex, Edge, Vertex) -> Void = { _, _, _ in }
            ) -> [Vertex]? {
                while !cancellation.hasRunOut {
                    if frames.isEmpty {
                        guard let root = roots.next(), !cancellation.hasRunOut else { return nil }
                        onRoot(root)
                        guard visits[root] == nil, !cancellation.hasRunOut else { continue }
                        discover(root)
                        continue
                    }
                    let current = frames.count - 1
                    if let edge = frames[current].edges.next() {
                        guard !cancellation.hasRunOut else { return nil }
                        observation?.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return nil }
                        guard let destination = graph.destination(of: edge) else { continue }
                        guard !cancellation.hasRunOut else { return nil }
                        let visit = visits[destination]
                        guard !cancellation.hasRunOut else { return nil }
                        guard let visit else {
                            onCandidate(frames[current].vertex, edge)
                            onDescent(edge)
                            guard !cancellation.hasRunOut else { return nil }
                            discover(destination)
                            continue
                        }

                        let destinationIndex: Int
                        switch visit {
                            case .active(let index):
                                observation?.receive(.backEdgeEncountered(edge))
                                destinationIndex = index
                            case .finished(let index):
                                observation?.receive(.crossEdgeEncountered(edge))
                                destinationIndex = index
                            case .assigned:
                                onCandidate(frames[current].vertex, edge)
                                observation?.receive(.crossEdgeEncountered(edge))
                                continue
                        }
                        // An assigned target is in a different component and cannot close a cycle.
                        onInternalEdge(frames[current].vertex, edge, destination)
                        frames[current].lowLink = Swift.min(frames[current].lowLink, destinationIndex)
                        continue
                    }

                    // A cancelled row also ends with nil, even if it still has back edges.
                    guard !cancellation.hasRunOut else { return nil }
                    let frame = frames.removeLast()
                    observation?.receive(.vertexFinished(frame.vertex))
                    guard !cancellation.hasRunOut else { return nil }
                    if let parent = frames.indices.last {
                        onReturn(frames[parent].vertex, frame.vertex, frame.lowLink < frame.index)
                        frames[parent].lowLink = Swift.min(frames[parent].lowLink, frame.lowLink)
                    }
                    if frame.index == frame.lowLink { return finishComponent(root: frame.vertex, at: frame.index) }
                    visits[frame.vertex] = .finished(index: frame.index)
                }
                return nil
            }

            @inlinable
            mutating func finishComponent(root: Vertex, at index: Int) -> [Vertex]? {
                var component: [Vertex] = []
                component.reserveCapacity(sccStack.count - index)
                while sccStack.count > index {
                    let member = sccStack.removeLast()
                    visits[member] = .assigned
                    guard !cancellation.hasRunOut else { return nil }
                    component.append(member)
                }
                observation?.receive(.componentStarted(root))
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.componentFinished(component))
                return cancellation.hasRunOut ? nil : component
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension TarjanStronglyConnectedComponents.Event: VertexDiscoveredEvent, VertexFinishedEvent, EdgeExaminedEvent, ComponentFinishedEvent {
        /// Returns the vertices of a completed component.
        @inlinable
        public static func finishedComponent(from event: Self) -> [Graph.VertexDescriptor]? {
            guard case .componentFinished(let vertices) = event else { return nil }
            return vertices
        }

        /// Returns a finished vertex carried by the event.
        @inlinable
        public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexFinished(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexDiscovered(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @inlinable
        func cycleBreakingEdges<Weight: NonnegativeWeight>(weight: CostDefinition<Self, Weight>) -> [EdgeDescriptor] {
            let cancellation = GraphCancellation(Self.self)
            // Capture rows while Tarjan consumes them. Search order may differ from listing order.
            guard var traversal = TarjanRun<Self>.Components(graph: self, observation: nil) else { return [] }
            var order: [VertexDescriptor] = []
            // A tree edge can close a cycle only if its child stays on the SCC stack.
            // Keep it just until the child returns, before scanning the next sibling.
            var pending: [EdgeDescriptor] = []
            var rows: [VertexDescriptor: [(EdgeDescriptor, VertexDescriptor)]] = [:]
            var groups: [[VertexDescriptor]] = []
            while let group = traversal.next(
                onRoot: { order.append($0) },
                onCandidate: { _, _ in },
                onDescent: { pending.append($0) },
                onReturn: { source, target, sameComponent in
                    let edge = pending.removeLast()
                    if sameComponent { rows[source, default: []].append((edge, target)) }
                },
                onInternalEdge: { rows[$0, default: []].append(($1, $2)) }
            ) {
                groups.append(group)
            }
            guard !cancellation.hasRunOut else { return [] }
            let components = StronglyConnectedComponentsResult(components: groups, cancellation: cancellation)
            // Number the vertices within their component. An edge between two components is never on a cycle.
            var numbers: [VertexDescriptor: Int] = [:]
            for component in components.components where component.count > 1 {
                for (number, vertex) in component.enumerated() { numbers[vertex] = number }
            }
            var inside: [(edge: EdgeDescriptor, component: Int, source: Int, destination: Int)] = []
            // The result has no cost, so sums that do not fit the weight type must not stop it.
            var cutters: [Int: CycleCutter<RelaxationDistance<Weight.Distance>>] = [:]
            for vertex in order {
                guard !cancellation.hasRunOut, let component = components.vertexToComponent[vertex] else { return [] }
                let source = numbers[vertex] ?? 0
                for (edge, target) in rows.removeValue(forKey: vertex) ?? [] {
                    guard !cancellation.hasRunOut else { return [] }
                    guard components.vertexToComponent[target] == component else { continue }
                    let destination = numbers[target] ?? 0
                    inside.append((edge, component, source, destination))
                    guard source != destination else { continue }
                    let size = components.components[component].count
                    cutters[component, default: CycleCutter(vertexCount: size)]
                        .add(from: source, to: destination, weight: RelaxationDistance(weight.costToExplore(edge, self).distance))
                }
            }
            let cuts = cutters.mapValues { (cutter: $0, links: $0.cut(cancellation)) }
            guard !cancellation.hasRunOut else { return [] }
            return inside.filter { edge in
                guard edge.source != edge.destination, let (cutter, links) = cuts[edge.component] else { return true }
                return links.contains(cutter.link(from: edge.source, to: edge.destination))
            }.map(\.edge)
        }
    }
#endif
