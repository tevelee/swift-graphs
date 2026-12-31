#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import HeapModule

    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Kahn's ready queue is the result in FIFO order. Route queries already know
        /// the in-degrees and can supply successors without reading the graph again.
        @inlinable
        func kahnOrder(
            startingWith roots: [VertexDescriptor],
            inDegree: inout DictionaryPropertyMap<VertexDescriptor, Int>,
            forEachSuccessor: (VertexDescriptor, (VertexDescriptor) -> Void) -> Void
        ) -> [VertexDescriptor] {
            var order = roots
            var next = 0
            while next < order.count && !hasRunOut {
                let end = order.count
                advanceGeneration(from: next, order: &order, inDegree: &inDegree, forEachSuccessor: forEachSuccessor)
                next = end
            }
            return order
        }

        @inlinable
        func advanceGeneration(
            from start: Int,
            order: inout [VertexDescriptor],
            inDegree: inout DictionaryPropertyMap<VertexDescriptor, Int>,
            forEachSuccessor: (VertexDescriptor, (VertexDescriptor) -> Void) -> Void
        ) {
            // Freeze the end before appending newly ready vertices.
            for index in start ..< order.count {
                guard !hasRunOut else { return }
                forEachSuccessor(order[index]) { successor in
                    if releaseDependency(&inDegree[successor]) { order.append(successor) }
                }
            }
        }
    }

    /// Decrement and check the same entry before ending the mutable subscript access.
    @inlinable
    func releaseDependency(_ remaining: inout Int) -> Bool {
        remaining -= 1
        return remaining == 0
    }

    /// Kahn's algorithm for topological sorting.
    ///
    /// This algorithm works by repeatedly removing vertices with no incoming edges.
    /// If all vertices are processed, the graph is acyclic and the order is a valid topological sort.
    /// If some vertices remain, the graph contains a cycle.
    ///
    /// The initial scan reads each outgoing edge sequence once. It keeps destinations for
    /// scheduling and cycle detection, and edge descriptors for observers of the release pass.
    ///
    /// - Complexity: O(V + E) time and space in FIFO order. Prioritizing takes O(E + V log V) time.
    public struct Kahn<Graph: IncidenceGraph & VertexListGraph>: TopologicalSortAlgorithm where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Kahn’s algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// Every vertex that points to this one has been placed, so it is next in the order.
            case vertexDiscovered(Vertex)
            /// An edge of the placed vertex was read, so its destination waits for one edge less.
            case edgeExamined(Edge)
            /// A vertex was placed. Its outgoing edges are read next.
            case vertexFinished(Vertex)
            /// The vertices of a cycle, which rules out an order. This is the last event.
            case cycleDetected([Vertex])
        }

        /// Selects one kind of event, as in `.observing(.vertexDiscovered)`.
        public enum EventCases {
            /// Selects vertices as they become next.
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .vertexDiscovered
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects vertices as they are placed.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
            /// Selects the cycle that rules out an order.
            public static var cycleDetected: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cycleDetected(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline var priority: ((Vertex, Vertex) -> Bool)?

        /// Chooses the next vertex among all currently ready vertices, including newly released successors.
        /// Supply a strict weak ordering. Ties follow the order in which vertices became ready.
        /// Sorting takes O(E + V log V). Generation queries still group by earliest possible generation.
        @inlinable
        public func prioritizing(by precedes: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.priority = precedes
            return copy
        }

        /// Creates a new Kahn's algorithm instance.
        @inlinable
        public init() {}

        /// Performs topological sort using Kahn's algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to sort topologically.
        ///   - observation: An optional observation of the algorithm progress.
        /// - Returns: The topological sort result.
        @inlinable public func topologicalSort(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> TopologicalSortResult<Graph.VertexDescriptor> {
            topologicalSort(in: graph, observation: observation, retaining: { _, _ in })
        }

        @inlinable
        func topologicalSort<Input: IncidenceGraph & VertexListGraph>(
            in graph: Input,
            observation: AlgorithmObservation<Event>?,
            retaining: (Vertex, Edge) -> Void
        ) -> TopologicalSortResult<Vertex> where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            var state = Generations(graph: graph, observation: observation, retaining: retaining)
            if let priority { return state.prioritized(by: priority) }
            var ends: [Int] = []
            while let range = state.advance() { ends.append(range.upperBound) }
            let cycle = state.remainingCycle()
            var result = TopologicalSortResult(sortedVertices: state.order, hasCycle: state.incomplete, cycleVertices: cycle)
            if result.isValid, !state.cancellation.hasRunOut {
                result.scannedIncidences = state.scannedIncidences
                result.generationPlan = .fifo(vertices: state.vertices, ends: ends)
            }
            return result
        }

        @inlinable func readyGenerations(in graph: Graph) -> AlgorithmResults<[Vertex], Event> {
            AlgorithmResults { observation in
                var state = Generations(graph: graph, observation: observation)
                var positions: [Vertex: Int] = [:]
                return AnyIterator {
                    guard let range = state.advance() else {
                        if observation != nil { _ = state.remainingCycle() }
                        return nil
                    }
                    // Roots already follow the vertex listing. A path never needs an index.
                    if range.lowerBound == 0 || range.count == 1 { return Array(state.order[range]) }

                    // Successors may become ready in edge order. Match topologicalGenerations().
                    let cancellation = state.cancellation
                    if positions.isEmpty {
                        let ordering =
                            cancellation.enabled
                            ? VertexOrdering(orderedVertices: state.vertices, cancellation: cancellation)
                            : VertexOrdering(orderedVertices: state.vertices)
                        positions = ordering.vertexPositions
                        guard !cancellation.hasRunOut else { return nil }
                    }
                    if !cancellation.enabled {
                        return state.order[range].sorted { [positions] in
                            positions[$0, default: .max] < positions[$1, default: .max]
                        }
                    }
                    var batch = Array(state.order[range])
                    cancellation.sort(&batch) { [positions] in
                        let left = positions[$0, default: .max]
                        return !cancellation.hasRunOut && left < positions[$1, default: .max]
                    }
                    return cancellation.hasRunOut ? nil : batch
                }
            }
        }

        @usableFromInline struct Ready: Comparable {
            @usableFromInline let vertex: Vertex
            @usableFromInline let position: Int
            @usableFromInline let cancellation: GraphCancellation
            @usableFromInline let precedes: (Vertex, Vertex) -> Bool

            @inlinable init(vertex: Vertex, position: Int, cancellation: GraphCancellation, precedes: @escaping (Vertex, Vertex) -> Bool) {
                self.vertex = vertex
                self.position = position
                self.cancellation = cancellation
                self.precedes = precedes
            }

            @inlinable static func == (lhs: Self, rhs: Self) -> Bool { lhs.position == rhs.position }

            @inlinable static func < (lhs: Self, rhs: Self) -> Bool {
                if !lhs.cancellation.hasRunOut, lhs.precedes(lhs.vertex, rhs.vertex) { return true }
                if !lhs.cancellation.hasRunOut, lhs.precedes(rhs.vertex, lhs.vertex) { return false }
                return lhs.position < rhs.position
            }
        }

        // A row may be single-pass. Retain the targets used to count dependencies.
        // Observers and critical paths also need the original edge descriptors.
        // Store both in scan order so one range per vertex indexes either buffer.
        @usableFromInline struct Rows {
            @usableFromInline var ranges: [Vertex: Range<Int>] = [:]
            @usableFromInline var targets: [Vertex?] = []
            @usableFromInline var edges: [Edge] = []
            @inlinable init() {}
        }

        @usableFromInline struct Generations<Input: IncidenceGraph & VertexListGraph> where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            @usableFromInline let scannedIncidences: Int
            @usableFromInline let graph: Input
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline let vertices: [Vertex]
            @usableFromInline let rows: Rows
            @usableFromInline let cancellation = GraphCancellation(Input.self)
            @usableFromInline var order: [Vertex]
            @usableFromInline var inDegree: DictionaryPropertyMap<Vertex, Int>
            @usableFromInline var next = 0

            @inlinable init(
                graph: Input,
                observation: AlgorithmObservation<Event>?,
                retainingEdges: Bool = false,
                retaining: (Vertex, Edge) -> Void = { _, _ in }
            ) {
                self.graph = graph
                self.observation = observation
                let vertices: [Vertex] = cancellation.hasRunOut ? [] : graph.vertexIndex().descriptors.elements
                self.vertices = vertices
                var scanned = 0
                var degrees = DictionaryPropertyMap<Vertex, Int>(Dictionary(minimumCapacity: vertices.count), defaultValue: 0)
                var rows = Rows()
                for vertex in vertices {
                    guard !cancellation.hasRunOut else { break }
                    let start = rows.targets.count
                    var edges = graph.outgoingEdges(of: vertex).makeIterator()
                    while !cancellation.hasRunOut, let edge = edges.next() {
                        guard !cancellation.hasRunOut else { break }
                        retaining(vertex, edge)
                        guard !cancellation.hasRunOut else { break }
                        scanned += 1
                        observation?.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { break }
                        let target = graph.destination(of: edge)
                        guard !cancellation.hasRunOut else { break }
                        if let target { degrees[target] += 1 }
                        rows.targets.append(target)
                        if retainingEdges || observation != nil { rows.edges.append(edge) }
                    }
                    guard !cancellation.hasRunOut else { break }
                    if start < rows.targets.count { rows.ranges[vertex] = start ..< rows.targets.count }
                }
                self.rows = rows
                // The initial roots and every later generation share one queue.
                order = []
                if !cancellation.hasRunOut {
                    order.reserveCapacity(vertices.count)
                    for vertex in vertices {
                        guard !cancellation.hasRunOut else { break }
                        if degrees[vertex] == 0 { order.append(vertex) }
                    }
                }
                inDegree = degrees
                scannedIncidences = scanned
            }

            @inlinable static func release(
                _ vertex: Vertex,
                rows: Rows,
                cancellation: GraphCancellation,
                observation: AlgorithmObservation<Event>?,
                visit: (Vertex) -> Void
            ) {
                observation?.receive(.vertexDiscovered(vertex))
                guard !cancellation.hasRunOut else { return }
                observation?.receive(.vertexFinished(vertex))
                guard !cancellation.hasRunOut, let range = rows.ranges[vertex] else { return }
                for index in range {
                    guard !cancellation.hasRunOut else { return }
                    observation?.receive(.edgeExamined(rows.edges[index]))
                    guard !cancellation.hasRunOut else { return }
                    if let target = rows.targets[index] { visit(target) }
                }
            }

            @inlinable
            mutating func prioritized(by precedes: @escaping (Vertex, Vertex) -> Bool) -> TopologicalSortResult<Vertex> {
                var levels = DictionaryPropertyMap<Vertex, Int>(defaultValue: 0)
                let cancellation = self.cancellation
                var ready = Heap<Ready>()
                var position = 0
                func enqueue(_ vertex: Vertex) {
                    ready.insert(Ready(vertex: vertex, position: position, cancellation: cancellation, precedes: precedes))
                    position += 1
                }
                func updateLevel(_ level: inout Int, from predecessorLevel: Int) {
                    level = max(level, predecessorLevel + 1)
                }
                for vertex in order {
                    guard !cancellation.hasRunOut else { break }
                    enqueue(vertex)
                }
                order.removeAll(keepingCapacity: true)
                while !cancellation.hasRunOut, let item = ready.popMin(), !cancellation.hasRunOut {
                    let vertex = item.vertex
                    order.append(vertex)
                    guard let level = cancellation.checkedRead(levels[vertex]) else { break }
                    Self.release(vertex, rows: rows, cancellation: cancellation, observation: observation) { successor in
                        updateLevel(&levels[successor], from: level)
                        guard !cancellation.hasRunOut else { return }
                        if releaseDependency(&inDegree[successor]) { enqueue(successor) }
                    }
                }
                var result = TopologicalSortResult(sortedVertices: order, hasCycle: incomplete, cycleVertices: remainingCycle())
                if result.isValid, !cancellation.hasRunOut {
                    let savedLevels = cancellation.collected(vertices.lazy.map { levels[$0] })
                    guard !cancellation.hasRunOut else { return result }
                    result.scannedIncidences = scannedIncidences
                    result.generationPlan = .levels(vertices: vertices, levels: savedLevels)
                }
                return result
            }

            @inlinable mutating func advance() -> Range<Int>? {
                guard next < order.count, !graph.hasRunOut else { return nil }
                let range = next ..< order.count
                graph.advanceGeneration(from: next, order: &order, inDegree: &inDegree) { [rows, cancellation, observation] vertex, visit in
                    Self.release(vertex, rows: rows, cancellation: cancellation, observation: observation, visit: visit)
                }
                next = range.upperBound
                return graph.hasRunOut ? nil : range
            }

            @inlinable var incomplete: Bool { order.count != vertices.count }

            @inlinable func remainingCycle() -> [Vertex] {
                guard incomplete, !graph.hasRunOut else { return [] }
                var blocked: [Vertex] = []
                cancellation.forEach(vertices) { vertex in
                    if inDegree[vertex] > 0 { blocked.append(vertex) }
                }
                guard !cancellation.hasRunOut else { return [] }
                let cycle = cycle(among: blocked)
                guard !graph.hasRunOut else { return [] }
                observation?.receive(.cycleDetected(cycle))
                return cycle
            }

            /// Every blocked vertex has a predecessor among the remaining vertices.
            /// Following those edges backward must eventually revisit a vertex.
            @inlinable
            func cycle(among unprocessed: [Vertex]) -> [Vertex] {
                var remaining = Set<Vertex>(minimumCapacity: unprocessed.count)
                cancellation.forEach(unprocessed) { remaining.insert($0) }
                var predecessors = SparsePropertyMap<Vertex, Vertex>()
                for vertex in unprocessed {
                    guard !cancellation.hasRunOut else { return [] }
                    guard let range = rows.ranges[vertex] else { continue }
                    for successor in rows.targets[range] {
                        guard !cancellation.hasRunOut else { return [] }
                        guard let successor, remaining.contains(successor) else { continue }
                        guard !cancellation.hasRunOut else { return [] }
                        if predecessors[successor] == nil, !cancellation.hasRunOut { predecessors[successor] = vertex }
                    }
                }
                guard let start = unprocessed.first, predecessors.values.count == remaining.count else { return [] }
                guard
                    let backward = try? Orbit(
                        from: start,
                        successor: { vertex in
                            try cancellation.checking { predecessors[vertex]! }
                        }
                    )
                else { return [] }
                return cancellation.collected(backward.vertices[backward.cycleStart...].reversed())
            }
        }
    }

    extension Kahn.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension Kahn: ScansTopologicalInput {}

    extension Kahn.Event: VertexDiscoveredEvent, VertexFinishedEvent, EdgeExaminedEvent {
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
