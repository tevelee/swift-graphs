#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import HeapModule

    /// Prim's algorithm for finding minimum spanning trees.
    ///
    /// This algorithm finds the MST by starting from a vertex and greedily adding
    /// the minimum weight edge that connects a vertex in the MST to a vertex not in the MST.
    ///
    /// An edge joins its endpoints in both directions, so a directed graph and its `.undirected()` view get trees of the
    /// same weight. A directed graph has to be read completely before the first edge is selected.
    ///
    /// - Complexity: O(E log V) where E is the number of edges and V is the number of vertices
    public struct Prim<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Equatable
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// The event type published by Prim's algorithm.
        public typealias Event = MinimumSpanningTreeEvent<Vertex, Edge, Weight>

        /// A priority queue item for Prim's algorithm.
        @usableFromInline
        struct PriorityItem {
            @usableFromInline
            let weight: Weight
            @usableFromInline
            let edge: Edge
            @usableFromInline
            let destination: Vertex
            @usableFromInline let precedes: ((PriorityItem, PriorityItem) -> Bool)?

            @inlinable
            init(weight: Weight, edge: Edge, destination: Vertex, precedes: ((PriorityItem, PriorityItem) -> Bool)?) {
                self.precedes = precedes
                self.weight = weight
                self.edge = edge
                self.destination = destination
            }
        }

        @usableFromInline var tieBreak: ((Edge, Edge) -> Bool)?

        /// Uses a strict weak ordering to choose between equal-weight edges only.
        @inlinable
        public func breakingTies(by precedes: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.tieBreak = precedes
            return copy
        }

        /// The edge weight definition.
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a graph-wide Prim strategy.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.edgeWeight = weight
        }

        /// Spans only the component containing this vertex, preserving the tie order.
        @inlinable
        public func startingAt(_ vertex: Vertex) -> Component {
            Component(strategy: self, start: vertex)
        }

        /// Prim restricted to a single component. The start chooses the component
        /// without designating a root in the resulting tree.
        public struct Component: SpanningTreeEdgesAlgorithm {
            @usableFromInline let strategy: Prim
            @usableFromInline let start: Vertex

            @inlinable
            init(strategy: Prim, start: Vertex) {
                self.strategy = strategy
                self.start = start
            }

            /// Uses a strict weak ordering to choose between equal-weight edges only.
            @inlinable
            public func breakingTies(by precedes: @escaping (Edge, Edge) -> Bool) -> Self {
                strategy.breakingTies(by: precedes).startingAt(start)
            }

            /// Returns the tree containing the start, or nil if the vertex is absent or selection is interrupted.
            @inlinable
            public func minimumSpanningTree(
                in graph: Graph,
                observation: AlgorithmObservation<Event>?
            ) -> MinimumSpanningTree<Graph, Weight>? {
                var selection = Selection(strategy, graph: graph, start: start, observation: observation)
                return MinimumSpanningTree(selection.finish())
            }

            /// Yields accepted edges in the start vertex's component.
            @inlinable
            public func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Edge, Event> {
                strategy.edges(in: graph, start: start)
            }
        }

        /// Selects the minimum spanning forest in algorithm order.
        @inlinable
        public func minimumSpanningForest(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MinimumSpanningForest<Graph, Weight> {
            var selection = Selection(self, graph: graph, start: nil, observation: observation)
            return selection.finish()
        }

        @usableFromInline struct Selection {
            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let graph: Graph
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline let edgeWeight: CostDefinition<Graph, Weight>
            @usableFromInline let precedes: ((PriorityItem, PriorityItem) -> Bool)?
            @usableFromInline var vertexCount: Int?
            @usableFromInline enum State { case queued, selected }
            @usableFromInline var state: [Vertex: State] = [:]
            @usableFromInline var queue = Heap<PriorityItem>()
            @usableFromInline var vertices: [Vertex] = []
            @usableFromInline var roots: Graph.Vertices.Iterator?
            @usableFromInline var pending: Vertex?
            /// Both ends of every edge in a directed graph, whose own rows show an edge at its source only.
            @usableFromInline var index: WeakIncidenceIndex<Graph>?
            @usableFromInline var nextRoot = 0

            @inlinable init(_ strategy: Prim, graph: Graph, start: Vertex?, observation: AlgorithmObservation<Event>?) {
                self.graph = graph
                self.observation = observation
                edgeWeight = strategy.edgeWeight
                // A heap operation can compare multiple pairs after a weight cancels.
                let check = cancellation
                let tieBreak = strategy.tieBreak
                if check.enabled || tieBreak != nil {
                    precedes = { first, second in
                        guard !check.hasRunOut else { return false }
                        return check.prefersSpanningEdge(
                            first.edge,
                            weight: first.weight,
                            over: second.edge,
                            weight: second.weight,
                            breakingTiesBy: tieBreak
                        )
                    }
                } else {
                    precedes = nil
                }
                guard !cancellation.hasRunOut else { return }
                if !graph.isUndirected {
                    if let index = WeakIncidenceIndex(graph, symmetric: false, retainingEdges: true) {
                        self.index = index
                        vertexCount = index.members.count
                        if let start {
                            nextRoot = index.members.count
                            guard index.positions[start] != nil else { return }
                            state[start] = .selected
                            vertices.append(start)
                            pending = start
                        }
                        return
                    }
                    guard !cancellation.hasRunOut else { return }
                }
                // A separate vertexCount query can exhaust a single-pass listing.
                // Keep the early exit for lists that supply an exact count in O(1).
                let listing = graph.vertices()
                guard !cancellation.hasRunOut else { return }
                vertexCount = (listing as? any RandomAccessCollection)?.count
                if let start {
                    guard listing.contains(start) else { return }
                    state[start] = .selected
                    vertices.append(start)
                    pending = start
                } else {
                    roots = listing.makeIterator()
                    if let vertexCount {
                        vertices.reserveCapacity(vertexCount)
                        state.reserveCapacity(vertexCount)
                    }
                }
            }

            /// The next vertex to consider as the start of another component.
            @inlinable mutating func root() -> Vertex? {
                guard let index else { return roots?.next() }
                guard nextRoot < index.members.count else { return nil }
                defer { nextRoot += 1 }
                return index.members[nextRoot]
            }

            /// Prepares an edge for the queue, unless its destination is already in the tree or the search was cancelled.
            @inline(__always) @inlinable
            mutating func candidate(for edge: Edge, to destination: Vertex, visited: (Edge) -> Void) -> PriorityItem? {
                switch state[destination] {
                    case .selected:
                        visited(edge)
                        return nil
                    case .queued: break
                    case nil: state[destination] = .queued
                }
                observation?.receive(.edgeExamined(edge))
                guard !cancellation.hasRunOut else { return nil }
                let weight = edgeWeight.costToExplore(edge, graph)
                guard !cancellation.hasRunOut else { return nil }
                return PriorityItem(weight: weight, edge: edge, destination: destination, precedes: precedes)
            }

            /// Queues the edges at both ends of a directed graph's vertex.
            @inlinable mutating func expand(_ vertex: Vertex, in index: WeakIncidenceIndex<Graph>, visited: (Edge) -> Void) {
                guard let position = index.positions[vertex] else { return }
                let hasIncoming = index.incoming.starts[position] < index.incoming.starts[position + 1]
                var outgoing: [Int: PriorityItem] = [:]
                for (_, neighbor, slot) in index.outgoingEdges(of: position) {
                    guard !cancellation.hasRunOut else { return }
                    guard let item = candidate(for: index.originalEdge(slot), to: index.members[neighbor], visited: visited) else { continue }
                    switch slot {
                        case .outgoing:
                            if hasIncoming, outgoing[neighbor].map({ item < $0 }) ?? true { outgoing[neighbor] = item }
                        case .incoming:
                            // Follow an edge backward only if none that points forward is as good. A graph that stores
                            // each link both ways then gets a tree whose edges lead away from the start.
                            if let forward = outgoing[neighbor], !(item < forward) { continue }
                    }
                    queue.insert(item)
                }
            }

            @inlinable mutating func finish() -> MinimumSpanningForest<Graph, Weight> {
                var edges: [Edge] = []
                var total = RelaxationDistance<Weight>.zero
                let graph = self.graph
                let matches = cancellation.hasRunOut ? nil : MinimumSpanningForest<Graph, Weight>.reverseMatcher(for: graph)
                var reverse: [Edge] = []

                // Each accepted edge leads to the very next row. Only its opposite
                // has the same identity, even when parallel links precede it.
                func checkReverse(_ edge: Edge) {
                    if let matches, reverse.count < edges.count, let parent = edges.last, matches(graph, parent, edge) {
                        reverse.append(edge)
                    }
                }

                while let item = next(visited: checkReverse) {
                    edges.append(item.edge)
                    total += RelaxationDistance(item.weight)
                }
                return MinimumSpanningForest(
                    unchecked: graph,
                    vertices: vertices,
                    edges: edges,
                    total: total,
                    reverseEdges: matches == nil ? nil : reverse
                )
            }

            @inlinable mutating func next(visited: (Edge) -> Void = { _ in }) -> (edge: Edge, weight: Weight)? {
                while !cancellation.hasRunOut {
                    // Defer reading the accepted vertex's edges until the next request.
                    if let vertex = pending {
                        pending = nil
                        observation?.receive(.vertexExamined(vertex))
                        guard !cancellation.hasRunOut else { return nil }
                        if let index {
                            expand(vertex, in: index, visited: visited)
                        } else {
                            for edge in graph.outgoingEdges(of: vertex) {
                                guard !cancellation.hasRunOut else { return nil }
                                guard let destination = graph.destination(of: edge), !cancellation.hasRunOut else { continue }
                                if let item = candidate(for: edge, to: destination, visited: visited) { queue.insert(item) }
                            }
                        }
                    }
                    guard !cancellation.hasRunOut, vertices.count != vertexCount else { return nil }
                    // On a sequence of unknown length the last accepted vertex can
                    // leave a heap of obsolete edges, particularly on dense graphs.
                    if vertexCount == nil && state.count == vertices.count && !queue.isEmpty { queue = Heap() }
                    if let item = queue.popMin() {
                        guard !cancellation.hasRunOut else { return nil }
                        observation?.receive(.edgeExamined(item.edge))
                        guard !cancellation.hasRunOut else { return nil }
                        guard state.updateValue(.selected, forKey: item.destination) != .selected else {
                            observation?.receive(.edgeSkipped(item.edge, reason: "Destination already in MST"))
                            continue
                        }
                        vertices.append(item.destination)
                        pending = item.destination
                        observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                        return cancellation.hasRunOut ? nil : (item.edge, item.weight)
                    }
                    guard let root = root() else { return nil }
                    if state[root] == nil {
                        state[root] = .selected
                        vertices.append(root)
                        pending = root
                    }
                }
                return nil
            }
        }
    }

    extension Prim: SpanningTreeEdgesAlgorithm {
        /// Yields each accepted edge before expanding its destination.
        @inlinable public func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Edge, Event> {
            edges(in: graph, start: nil)
        }

        @inlinable internal func edges(in graph: Graph, start: Vertex?) -> AlgorithmResults<Edge, Event> {
            AlgorithmResults { observation in
                var selection = Selection(self, graph: graph, start: start, observation: observation)
                return AnyIterator { selection.next()?.edge }
            }
        }
    }

    extension Prim.PriorityItem: Comparable {
        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.precedes?(lhs, rhs) ?? (lhs.weight < rhs.weight)
        }

        @inlinable
        static func == (lhs: Self, rhs: Self) -> Bool {
            !(lhs < rhs) && !(rhs < lhs)
        }
    }
#endif
