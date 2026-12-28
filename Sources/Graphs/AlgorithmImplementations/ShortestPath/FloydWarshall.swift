#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import OrderedCollections

    extension FloydWarshall {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// A distance-table update reported by Floyd-Warshall.
        public struct DistanceUpdate {
            /// The path source.
            public let source: Vertex
            /// The path destination.
            public let destination: Vertex
            /// The updated distance, including any final correction for rounding.
            public let distance: Cost<Weight>

            /// Creates a distance-update payload.
            @inlinable
            init(source: Vertex, destination: Vertex, distance: Cost<Weight>) {
                self.source = source
                self.destination = destination
                self.distance = distance
            }
        }

        /// An event emitted while Floyd-Warshall runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex was examined.
            case vertexExamined(Vertex)
            /// An edge was examined.
            case edgeExamined(Edge)
            /// A distance-table entry was updated.
            case distanceUpdated(DistanceUpdate)
            /// An intermediate-vertex iteration was completed.
            case intermediateVertexCompleted(Int)
        }

        /// Selectors for Floyd-Warshall events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects distance updates.
            public static var distanceUpdated: AlgorithmEventCase<Event, DistanceUpdate> {
                .init {
                    guard case .distanceUpdated(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects completed intermediate-vertex indices.
            public static var intermediateVertexCompleted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .intermediateVertexCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
        }
    }

    extension FloydWarshall.DistanceUpdate: Sendable where Graph.VertexDescriptor: Sendable, Weight: Sendable {}
    extension FloydWarshall.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Weight: Sendable {}

    /// One run of ``FloydWarshall`` over a graph.
    @usableFromInline
    struct FloydWarshallRun<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        @usableFromInline typealias Vertex = FloydWarshall<Graph, Weight>.Vertex
        @usableFromInline typealias Edge = FloydWarshall<Graph, Weight>.Edge
        @usableFromInline typealias DistanceUpdate = FloydWarshall<Graph, Weight>.DistanceUpdate
        @usableFromInline typealias Event = FloydWarshall<Graph, Weight>.Event

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a new Floyd-Warshall algorithm instance.
        ///
        /// - Parameters:
        ///   - graph: The graph to compute shortest paths for.
        ///   - edgeWeight: The cost definition for edge weights.
        @inlinable
        init(
            on graph: Graph,
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.graph = graph
            self.edgeWeight = edgeWeight
        }

        @usableFromInline
        typealias Arc = AllPairsShortestPaths<Vertex, Edge, Weight>.CapturedArc

        /// Adds up the cost of each route in travel order, then takes cheaper arcs until none is left.
        ///
        /// Combining subpaths can round differently than adding up costs from the source. The routes are nearly
        /// always the cheapest ones already, so this usually reads each arc once.
        /// - Returns: `nil` if a cycle seems to lower its own cost, or if the task is cancelled.
        @inlinable
        func settled(
            from source: Int,
            last: inout [Int?],
            arcs: [Arc],
            cancellation: GraphCancellation
        ) -> [RelaxationDistance<Weight>?]? {
            guard last[source] == nil else { return nil }
            var distances = [RelaxationDistance<Weight>?](repeating: nil, count: last.count)
            distances[source] = .zero
            var route: [Int] = []
            for j in last.indices where last[j] != nil {
                var v = j
                while distances[v] == nil {
                    guard !cancellation.hasRunOut, let index = last[v], route.count < last.count else { return nil }
                    route.append(index)
                    v = arcs[index].source
                }
                while let index = route.popLast() {
                    let arc = arcs[index]
                    guard let start = distances[arc.source] else { return nil }
                    distances[arc.destination] = start + RelaxationDistance(arc.edge.cost)
                }
            }

            for _ in distances.indices {
                var improved = false
                for (index, arc) in arcs.enumerated() {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let start = distances[arc.source] else { continue }
                    let candidate = start + RelaxationDistance(arc.edge.cost)
                    if let end = distances[arc.destination], end <= candidate { continue }
                    guard arc.destination != source else { return nil }
                    distances[arc.destination] = candidate
                    last[arc.destination] = index
                    improved = true
                }
                guard improved else {
                    return reachesSource(source, distances: distances, last: last, arcs: arcs, cancellation: cancellation) ? distances : nil
                }
            }
            return nil
        }

        /// Whether a chain of tight arcs from the source realizes every finite distance.
        @inlinable
        func reachesSource(
            _ source: Int,
            distances: [RelaxationDistance<Weight>?],
            last: [Int?],
            arcs: [Arc],
            cancellation: GraphCancellation
        ) -> Bool {
            // Mark each vertex once. Reaching this walk's own mark means a cycle.
            var marks = [Int?](repeating: nil, count: distances.count)
            marks[source] = source
            for j in distances.indices where distances[j] != nil && marks[j] == nil {
                var v = j
                while marks[v] == nil {
                    guard !cancellation.hasRunOut, let index = last[v] else { return false }
                    let arc = arcs[index]
                    guard let prefix = distances[arc.source], prefix + RelaxationDistance(arc.edge.cost) == distances[v] else { return false }
                    marks[v] = j
                    v = arc.source
                }
                if marks[v] == j { return false }
            }
            return true
        }

        @inlinable
        func row(
            from i: Int,
            vertices: [Vertex],
            distances: [RelaxationDistance<Weight>?],
            last: [Int?],
            arcs: [Arc],
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?,
            negativeCycle: () -> Void
        ) -> AllPairsShortestPaths<Vertex, Edge, Weight>.Row? {
            guard !cancellation.hasRunOut else { return nil }
            func report(_ j: Int, _ cost: Cost<Weight>) {
                if let observation, cost != (distances[j]?.cost ?? .infinite) {
                    observation.receive(.distanceUpdated(.init(source: vertices[i], destination: vertices[j], distance: cost)))
                }
            }

            var last = last
            let canRound = Weight.self is any FloatingPoint.Type
            // A rounded diagonal can be negative even for a zero-cost cycle.
            // Floating-point rows use the checked relaxation fallback below.
            if !canRound, let diagonal = distances[i], diagonal < .zero {
                negativeCycle()
                return nil
            }
            guard let labels = canRound ? settled(from: i, last: &last, arcs: arcs, cancellation: cancellation) : distances else {
                guard !cancellation.hasRunOut else { return nil }
                return AllPairsShortestPaths<Vertex, Edge, Weight>
                    .recomputedRow(from: i, vertices: vertices, along: arcs, cancellation: cancellation, negativeCycle: negativeCycle, emit: report)
            }

            var predecessors: [Vertex: Edge?] = [:]
            var costs = [Vertex: Cost<Weight>](minimumCapacity: vertices.count)
            for j in vertices.indices {
                guard !cancellation.hasRunOut else { return nil }
                let cost = labels[j]?.cost ?? .infinite
                costs[vertices[j]] = cost
                if let index = last[j] { predecessors[vertices[j]] = arcs[index].edge.original }
                guard !cancellation.hasRunOut else { return nil }
                if canRound { report(j, cost) }
            }
            return cancellation.hasRunOut ? nil : (costs, predecessors)
        }

        // Inlined into the search, this loop would keep its values in memory instead of registers.
        /// Shortens the paths of one row with those that go through another vertex.
        ///
        /// The prefix is the distance to that vertex, and the suffixes are its own row. It reaches no destination outside the range.
        /// - Returns: `false` when the task is cancelled.
        @inlinable
        @inline(never)
        func extend(
            _ row: inout [RelaxationDistance<Weight>?],
            _ last: inout [Int?],
            by prefix: RelaxationDistance<Weight>,
            then suffixes: (distances: [RelaxationDistance<Weight>?], last: [Int?]),
            to destinations: Range<Int>,
            pollMask: Int,
            cancellation: GraphCancellation,
            improved: ((Int, Cost<Weight>) -> Void)?
        ) -> Bool {
            // Look for a cancellation between blocks of columns, so the loop over one block has no check.
            let edges = suffixes.last
            let block = cancellation.enabled ? pollMask + 1 : destinations.count
            var start = destinations.lowerBound
            while start < destinations.upperBound {
                guard !cancellation.hasRunOut else { return false }
                let end = min(start + block, destinations.upperBound)
                row.withUnsafeMutableBufferPointer { row in
                    suffixes.distances.withUnsafeBufferPointer { suffixes in
                        for j in start ..< end {
                            guard let suffix = suffixes[j] else { continue }
                            let candidate = prefix + suffix
                            if let previous = row[j], previous <= candidate { continue }
                            row[j] = candidate
                            last[j] = edges[j]
                            if let improved, candidate.wraps == 0, !cancellation.hasRunOut { improved(j, candidate.cost) }
                        }
                    }
                }
                start = end
            }
            return true
        }

        /// Computes shortest paths between all pairs of vertices.
        ///
        /// - Parameter observation: An optional observation of the algorithm's progress.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        func shortestPathsForAllPairs(observation: AlgorithmObservation<Event>? = nil) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            let cancellation = GraphCancellation(Graph.self)
            let (indices, listing) = graph.allPairsIndex()
            let vertices = indices.descriptors.elements
            guard !cancellation.hasRunOut else { return .empty }
            // Combine whole subpaths before converting to the public distance type.
            // Either half can be out of range even when the final distance fits.
            typealias Distance = RelaxationDistance<Weight>
            let empty = [Distance?](repeating: nil, count: vertices.count)
            var distances = Array(repeating: empty, count: vertices.count)
            var last = Array(repeating: [Int?](repeating: nil, count: vertices.count), count: vertices.count)
            var arcs: [Arc] = []

            // Keep the first cheapest incidence for each ordered pair. The
            // matrix stores offsets so edge descriptors need no equality.
            func store(_ i: Int, _ j: Int, _ edge: Edge, _ cost: Weight) -> Int {
                let arc: Arc = (i, (edge, cost), j)
                if let index = last[i][j] {
                    arcs[index] = arc
                    return index
                }
                arcs.append(arc)
                return arcs.count - 1
            }

            func improve(_ i: Int, _ j: Int, _ candidate: Distance, via index: @autoclosure () -> Int?) {
                if let previous = distances[i][j], previous <= candidate { return }
                distances[i][j] = candidate
                let offset = index()
                last[i][j] = offset
                if candidate.wraps == 0, let observation, !cancellation.hasRunOut {
                    observation.receive(.distanceUpdated(.init(source: vertices[i], destination: vertices[j], distance: candidate.cost)))
                }
            }

            func initializeRows() -> Bool {
                for (i, source) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { return false }
                    distances[i][i] = Distance(.zero)
                    observation?.receive(.vertexExamined(source))
                    guard !cancellation.hasRunOut else { return false }
                    for edge in graph.outgoingEdges(of: source) {
                        guard !cancellation.hasRunOut else { return false }
                        guard let destination = graph.destination(of: edge), !cancellation.hasRunOut, let j = indices[destination] else { continue }
                        guard !cancellation.hasRunOut else { return false }
                        observation?.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return false }
                        let cost = edgeWeight.costToExplore(edge, graph)
                        guard !cancellation.hasRunOut else { return false }
                        improve(i, j, Distance(cost), via: store(i, j, edge, cost))
                    }
                }
                return !cancellation.hasRunOut
            }
            guard initializeRows() else { return .empty }

            // Observers and custom arithmetic can cancel synchronously. With only
            // built-in arithmetic, bound external cancellation latency to 64 columns.
            let simple = Weight.self == Double.self || Weight.self == Float.self || Weight.self == Int.self || Weight.self == UInt.self
            let pollMask = simple && observation == nil ? 63 : 0

            // Going through k cannot make a missing k → j suffix reachable.
            // Trim the empty ends once, keeping the diagonal and any gaps inside.
            func columns(in row: [Distance?], diagonal: Int) -> Range<Int>? {
                var first = row.startIndex
                var end = row.endIndex
                while first < diagonal, row[first] == nil {
                    if first & pollMask == pollMask, cancellation.hasRunOut { return nil }
                    first += 1
                }
                guard !cancellation.hasRunOut else { return nil }
                while end > diagonal + 1, row[end - 1] == nil {
                    if end & pollMask == pollMask, cancellation.hasRunOut { return nil }
                    end -= 1
                }
                return first ..< end
            }

            for (k, intermediate) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return .empty }
                observation?.receive(.vertexExamined(intermediate))
                guard !cancellation.hasRunOut, let destinations = columns(in: distances[k], diagonal: k) else { return .empty }
                // Reusing a negative pivot can double the number of integer wraps
                // on each pass. Rounded diagonals still need the row repair below.
                if Weight.self is any FixedWidthInteger.Type, let pivot = distances[k][k], pivot < .zero {
                    return .init(status: .negativeCycle)
                }
                var suffixes = (distances: distances[k], last: last[k])
                for i in vertices.indices {
                    guard !cancellation.hasRunOut else { return .empty }
                    guard let prefix = distances[i][k] else { continue }
                    // Only a negative cycle through k shortens the paths from k itself.
                    if i == k, prefix >= .zero { continue }
                    let isComplete = extend(
                        &distances[i],
                        &last[i],
                        by: prefix,
                        then: suffixes,
                        to: destinations,
                        pollMask: pollMask,
                        cancellation: cancellation,
                        improved: observation.map { observation in
                            { j, cost in observation.receive(.distanceUpdated(.init(source: vertices[i], destination: vertices[j], distance: cost))) }
                        }
                    )
                    guard isComplete else { return .empty }
                    // A negative cycle through k also lowers its own row, for the rows after it.
                    if i == k { suffixes = (distances[k], last[k]) }
                }
                guard !cancellation.hasRunOut else { return .empty }
                observation?.receive(.intermediateVertexCompleted(k))
            }

            var negativeCycle = false
            let result = AllPairsShortestPaths<Vertex, Edge, Weight>(vertices: vertices, listing: listing, cancellation: cancellation) { i, _ in
                return row(
                    from: i,
                    vertices: vertices,
                    distances: distances[i],
                    last: last[i],
                    arcs: arcs,
                    cancellation: cancellation,
                    observation: observation,
                    negativeCycle: { negativeCycle = true }
                )
            }
            return negativeCycle ? .init(status: .negativeCycle) : result
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension FloydWarshall.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
