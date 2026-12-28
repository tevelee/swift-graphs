#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension TarjanArticulationPoints {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while the search for articulation points and bridges runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The search reached a vertex for the first time.
            case vertexDiscovered(Vertex)
            /// An edge was read from one of its endpoints. Both endpoints read it, whatever its direction.
            case edgeExamined(Edge)
            /// An edge led to a new vertex. Sent before that vertex is discovered.
            case treeEdgeEncountered(Edge)
            /// An edge led back to a vertex on the active path, other than the edge that the search arrived by.
            case backEdgeEncountered(Edge)
            /// Every edge of a vertex has been examined.
            case vertexFinished(Vertex)
            /// Removing this vertex splits its component. Sent once for each such vertex.
            case articulationPointFound(Vertex)
            /// Removing this edge splits its component.
            case bridgeFound(Edge)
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
            /// Selects edges that lead to new vertices.
            public static var treeEdgeEncountered: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .treeEdgeEncountered(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects edges back to the active path.
            public static var backEdgeEncountered: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .backEdgeEncountered(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects vertices as the search leaves them.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
            /// Selects articulation points.
            public static var articulationPointFound: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .articulationPointFound(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects bridges.
            public static var bridgeFound: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .bridgeFound(let value) = $0 else { return nil }
                    return value
                }
            }
        }
    }

    extension TarjanArticulationPoints.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    /// One run of ``TarjanArticulationPoints`` over a graph.
    @usableFromInline
    struct TarjanArticulationPointsRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        @usableFromInline typealias Vertex = TarjanArticulationPoints<Graph>.Vertex
        @usableFromInline typealias Edge = TarjanArticulationPoints<Graph>.Edge
        @usableFromInline typealias Event = TarjanArticulationPoints<Graph>.Event

        /// Low-link state for one active DFS vertex. The forest owns the row iterators.
        @usableFromInline
        struct Frame {
            @usableFromInline let vertex: Vertex
            @usableFromInline let discovery: Int
            @usableFromInline let treeEdge: Edge?
            @usableFromInline var low: Int
            @usableFromInline var childCount = 0
            @usableFromInline var reverse: Edge?

            @inlinable
            init(vertex: Vertex, discovery: Int, treeEdge: Edge?) {
                self.vertex = vertex
                self.discovery = discovery
                self.treeEdge = treeEdge
                low = discovery
            }
        }

        @usableFromInline let graph: Graph

        /// Creates a new Tarjan articulation points algorithm.
        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds cut vertices and bridges. Both orientations of an undirected bridge
        /// support membership queries, even if its incidences can be read only once.
        @inlinable
        func articulationPoints(
            observation: AlgorithmObservation<Event>? = nil
        ) -> ArticulationPointsResult<Vertex, Edge> {
            if graph.isUndirected {
                return analyze(
                    SymmetricIncidences(graph),
                    roots: graph.vertices(),
                    vertex: { $0 },
                    edge: { $0 },
                    symmetric: true,
                    observation: observation
                )
            }
            guard var index = WeakIncidenceIndex(graph, symmetric: false, retainingEdges: true) else {
                return .init(cutVertices: [], bridges: [])
            }
            index.pairReciprocalArcs()
            return analyze(
                index,
                roots: index.members.indices,
                vertex: { index.members[$0] },
                edge: index.originalEdge,
                symmetric: false,
                observation: observation
            )
        }

        @inlinable
        func analyze<Weak: IncidenceGraph, Key: Hashable, Label>(
            _ weak: Weak,
            roots: some Sequence<Key>,
            vertex: (Key) -> Vertex,
            edge: (Label) -> Edge,
            symmetric: Bool,
            observation: AlgorithmObservation<Event>?
        ) -> ArticulationPointsResult<Vertex, Edge>
        where Weak.VertexDescriptor == Key, Weak.EdgeDescriptor == (source: Key, destination: Key, edge: Label) {
            let cancellation = GraphCancellation(Graph.self)
            let interrupted = ArticulationPointsResult<Vertex, Edge>(cutVertices: [], bridges: [])
            var forest = DepthFirstSearchVisits<Weak>.Forest(graph: weak, observation: nil)
            var stack: [Frame] = []
            var active: [Key: Int] = [:]
            var time = 0
            var cuts: Set<Vertex> = []
            var bridges: [Edge] = []
            var reverseBridges: [Edge] = []

            func examine(_ incidence: Weak.EdgeDescriptor) -> Bool {
                guard !cancellation.hasRunOut else { return true }
                let original = edge(incidence.edge)
                observation?.receive(.edgeExamined(original))
                guard !cancellation.hasRunOut else { return true }
                guard let ancestor = active[incidence.destination], let current = stack.indices.last else { return false }

                // Skip just one incidence back to the parent. Another parallel edge
                // reaches the parent independently and rules out a bridge.
                if ancestor == current - 1, stack[current].reverse == nil {
                    stack[current].reverse = original
                } else {
                    observation?.receive(.backEdgeEncountered(original))
                    stack[current].low = min(stack[current].low, stack[ancestor].discovery)
                }
                return cancellation.hasRunOut
            }

            func recordCut(_ vertex: Vertex) {
                if cuts.insert(vertex).inserted { observation?.receive(.articulationPointFound(vertex)) }
            }

            for root in roots {
                guard !cancellation.hasRunOut else { return interrupted }
                guard forest.startTree(at: root) else { continue }
                while !cancellation.hasRunOut, let step = forest.advance(until: examine, allowing: { _, _, _ in true }) {
                    switch step {
                        case .discovered(let key, let via, _):
                            let treeEdge = via.map { edge($0.edge) }
                            if let treeEdge {
                                stack[stack.count - 1].childCount += 1
                                observation?.receive(.treeEdgeEncountered(treeEdge))
                                guard !cancellation.hasRunOut else { return interrupted }
                            }
                            time += 1
                            active[key] = stack.count
                            let member = vertex(key)
                            stack.append(Frame(vertex: member, discovery: time, treeEdge: treeEdge))
                            observation?.receive(.vertexDiscovered(member))

                        case .finished(let key):
                            active[key] = nil
                            let child = stack.removeLast()
                            if stack.isEmpty, child.childCount >= 2 { recordCut(child.vertex) }
                            guard !cancellation.hasRunOut else { return interrupted }
                            observation?.receive(.vertexFinished(child.vertex))
                            guard !cancellation.hasRunOut else { return interrupted }
                            guard let parent = stack.indices.last, let treeEdge = child.treeEdge else { continue }

                            stack[parent].low = min(stack[parent].low, child.low)
                            if parent != 0, child.low >= stack[parent].discovery {
                                recordCut(stack[parent].vertex)
                                guard !cancellation.hasRunOut else { return interrupted }
                            }
                            if child.low > stack[parent].discovery {
                                bridges.append(treeEdge)
                                if symmetric, let reverse = child.reverse { reverseBridges.append(reverse) }
                                observation?.receive(.bridgeFound(treeEdge))
                            }
                    }
                }
            }

            guard !cancellation.hasRunOut else { return interrupted }
            return .init(cutVertices: cuts, bridges: bridges, members: bridges + reverseBridges)
        }
    }

    extension WeakIncidenceIndex {
        /// Match each outgoing arc with at most one incoming arc from the same
        /// neighbor. Keep unmatched incoming slots in their original order.
        @inlinable
        mutating func pairReciprocalArcs() {
            let cancellation = GraphCancellation(Graph.self)
            var available = Array(repeating: 0, count: members.count)
            var write = 0
            for source in members.indices {
                guard !cancellation.hasRunOut else { return }
                let forward = successorStart[source] ..< successorStart[source + 1]
                for slot in forward { available[successorPositions[slot]] += 1 }
                let reverse = incoming.starts[source] ..< incoming.starts[source + 1]
                incoming.starts[source] = write
                for slot in reverse {
                    let neighbor = incoming.sources[slot]
                    if available[neighbor] > 0 {
                        available[neighbor] -= 1
                    } else {
                        incoming.sources[write] = neighbor
                        incoming.slots[write] = incoming.slots[slot]
                        write += 1
                    }
                }
                for slot in forward { available[successorPositions[slot]] = 0 }
            }
            incoming.starts[members.count] = write
            incoming.sources.removeLast(incoming.sources.count - write)
            incoming.slots.removeLast(incoming.slots.count - write)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension TarjanArticulationPoints.Event: VertexDiscoveredEvent, VertexFinishedEvent, EdgeExaminedEvent {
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
#endif
