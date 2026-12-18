#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Tarjan's algorithm for finding articulation points and bridges.
    ///
    /// Uses a single depth-first search tracking discovery times and low-link values
    /// to identify cut vertices and bridge edges in linear time.
    ///
    /// On a directed graph, reciprocal arcs are paired one for one, and unmatched
    /// arcs can be traversed from either endpoint. Use an undirected view to treat
    /// every stored arc as a distinct undirected edge.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct TarjanArticulationPoints<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public enum Event {
            case vertexDiscovered(Vertex)
            case edgeExamined(Edge)
            case treeEdgeEncountered(Edge)
            case backEdgeEncountered(Edge)
            case vertexFinished(Vertex)
            case articulationPointFound(Vertex)
            case bridgeFound(Edge)
        }

        public enum EventCases {
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexDiscovered(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var treeEdgeEncountered: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .treeEdgeEncountered(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var backEdgeEncountered: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .backEdgeEncountered(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexFinished(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var articulationPointFound: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .articulationPointFound(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var bridgeFound: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .bridgeFound(let value) = $0 else { return nil }
                    return value
                }
            }
        }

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
        public init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds cut vertices and bridges. Both orientations of an undirected bridge
        /// support membership queries, even if its incidences can be read only once.
        @inlinable
        public func articulationPoints(
            observation: AlgorithmObservation<Event>? = nil
        ) -> ArticulationPointsResult<Vertex, Edge> {
            if graph.isUndirected {
                return analyze(
                    WeakIncidenceGraph(graph),
                    roots: graph.vertices(),
                    vertex: { $0 },
                    edge: { $0 },
                    symmetric: true,
                    observation: observation
                )
            }
            guard var index = WeakIncidenceIndex(graph, retainingEdges: true) else {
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
            var forest = DepthFirstSearch<Weak>.Forest(graph: weak, observation: nil)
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
    extension TarjanArticulationPoints.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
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
