#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    /// The visits of an ``AStar`` search, lowest estimated total first. The search advances as you read them.
    public struct AStarVisits<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight,
        HScore: AdditiveArithmetic,
        FScore: Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// The best known distance to a vertex, infinite until the search reaches it.
        public typealias GScore = Cost<Weight>
        /// Details about a successful edge relaxation.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>
        /// The events reported while the search advances.
        public typealias Event = AStar<Graph, EdgeWeight, HScore, FScore>.Event

        /// An examined vertex with its cost from the source and the route that reached it.
        public struct Visit {
            public typealias Vertex = Graph.VertexDescriptor
            /// The edge type of the graph.
            public typealias Edge = Graph.EdgeDescriptor
            /// The type in which weights add up to the distance of a route.
            public typealias Weight = EdgeWeight.Distance
            /// The best known distance to a vertex, infinite until the search reaches it.
            public typealias GScore = AStarVisits.GScore

            /// The vertex where the search started.
            public let source: Vertex
            /// The vertex that the search settled in this step.
            public let currentVertex: Vertex
            /// The property that holds each vertex’s distance.
            public let gScoreProperty: any VertexProperty<GScore>.Type
            /// The property that holds the last edge of the route to each vertex.
            public let predecessorEdgeProperty: any VertexProperty<Edge?>.Type
            @usableFromInline
            let snapshot: WeightedSearchSnapshot<Vertex, Edge, Weight>

            @inlinable var propertyMap: any PropertyMap<Vertex, VertexPropertyValues> { snapshot.propertyMap }

            @inlinable
            init(source: Vertex, currentVertex: Vertex, labels: WeightedSearchLabels<Vertex, Edge, Weight>) {
                self.source = source
                self.currentVertex = currentVertex
                self.gScoreProperty = DistanceProperty<Weight>.self
                self.predecessorEdgeProperty = PredecessorEdgeProperty<Edge>.self
                self.snapshot = .labels(labels)
            }

            @inlinable
            init(
                source: Vertex,
                currentVertex: Vertex,
                gScoreProperty: any VertexProperty<GScore>.Type,
                predecessorEdgeProperty: any VertexProperty<Edge?>.Type,
                propertyMap: any PropertyMap<Vertex, VertexPropertyValues>
            ) {
                self.source = source
                self.currentVertex = currentVertex
                self.gScoreProperty = gScoreProperty
                self.predecessorEdgeProperty = predecessorEdgeProperty
                self.snapshot = .properties(propertyMap)
            }
        }

        /// A priority queue item for A* search.
        ///
        /// Contains a vertex and its total cost (g + h) for priority queue ordering.
        @usableFromInline struct PriorityItem {
            /// The vertex type of the graph.
            @usableFromInline typealias Vertex = Graph.VertexDescriptor
            /// The queued vertex.
            @usableFromInline let vertex: Vertex
            /// The distance to the vertex plus the estimate from there to the goal.
            @usableFromInline let totalCost: FScore

            @inlinable
            init(vertex: Vertex, totalCost: FScore) {
                self.vertex = vertex
                self.totalCost = totalCost
            }
        }

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let source: Vertex
        @usableFromInline
        var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
        @usableFromInline
        let heuristic: Heuristic<Graph, HScore>
        @usableFromInline
        let calculateTotalCost: (GScore, HScore) -> FScore

        /// Creates a search from the source.
        ///
        /// Vertices are examined in the order of the values that `calculateTotalCost` returns.
        @inlinable
        public init(
            on graph: Graph,
            from source: Vertex,
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight, HScore) -> FScore
        ) {
            self.graph = graph
            self.source = source
            self.configuration = .init(weight)
            self.heuristic = heuristic
            self.calculateTotalCost = { gScore, hScore in
                switch gScore {
                    case .infinite:
                        assertionFailure(".infinite means unreachable, but if it's being examined it should be reachable")
                        return calculateTotalCost(.zero, hScore)
                    case .finite(let weight):
                        return calculateTotalCost(weight, hScore)
                }
            }
        }

        @inlinable
        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
            Iterator(self, observation: observation)
        }

        /// An iterator for A* search results.
        ///
        /// Provides sequential access to A* search results, yielding one vertex
        /// at a time in the order they are processed by the algorithm.
        /// With an admissible but inconsistent heuristic, a cheaper route can cause
        /// the iterator to yield a previously examined vertex again. The iterator
        /// retains single-pass outgoing edges and reevaluates costs on every expansion.
        public struct Iterator {
            @usableFromInline var finished = false
            @usableFromInline
            let graph: Graph
            @usableFromInline
            let source: Vertex
            @usableFromInline
            var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
            @usableFromInline
            let heuristic: Heuristic<Graph, HScore>
            @usableFromInline
            let calculateTotalCost: (GScore, HScore) -> FScore
            @usableFromInline
            let observation: AlgorithmObservation<Event>?
            @usableFromInline
            var queue = Heap<PriorityItem>()
            @usableFromInline
            var openPriorities: [Vertex: FScore] = [:]

            @usableFromInline
            var labels = WeightedSearchLabels<Vertex, Edge, Weight>()

            @inlinable
            init(_ search: AStarVisits, observation: AlgorithmObservation<Event>?) {
                graph = search.graph
                source = search.source
                configuration = search.configuration
                if configuration.rows == nil { configuration.rows = .forReopening() }
                heuristic = search.heuristic
                calculateTotalCost = search.calculateTotalCost
                self.observation = observation

                guard configuration.expansions.remaining != 0 else { return }
                let distance = Weight.zero
                labels.record(distance, at: source)
                enqueue(source, at: .finite(distance))
            }

            @inlinable
            mutating func enqueue(_ vertex: Vertex, at cost: GScore) {
                guard !configuration.cancellation.hasRunOut else { return }
                let estimate = heuristic.estimatedCost(vertex, graph)
                guard !configuration.cancellation.hasRunOut else { return }
                let priority = calculateTotalCost(cost, estimate)
                guard !configuration.cancellation.hasRunOut else { return }
                openPriorities[vertex] = priority
                guard !configuration.cancellation.hasRunOut else { return }
                queue.insert(.init(vertex: vertex, totalCost: priority))
            }

            @inlinable
            public mutating func next() -> Visit? {
                guard !finished else { return nil }
                let visit = advance(expandingGoal: true, until: { _ in true })
                if visit == nil { finished = true }
                return visit
            }

            @inlinable
            mutating func advance(expandingGoal: Bool, until isGoal: (Vertex) -> Bool) -> Visit? {
                let cancellation = configuration.cancellation
                while !cancellation.hasRunOut, let current = extract() {
                    if !expandingGoal {
                        let matched = isGoal(current)
                        guard !cancellation.hasRunOut else { return nil }
                        if matched { return Visit(source: source, currentVertex: current, labels: labels) }
                    }
                    expand(current)
                    guard !cancellation.hasRunOut else { return nil }
                    if expandingGoal && isGoal(current) {
                        guard !cancellation.hasRunOut else { return nil }
                        return Visit(source: source, currentVertex: current, labels: labels)
                    }
                }
                return nil
            }

            @inlinable
            mutating func extract() -> Vertex? {
                guard configuration.expansions.take() else { return nil }
                let cancellation = configuration.cancellation
                while !cancellation.hasRunOut, let popped = queue.popMin() {
                    // Heap comparisons and vertex hashing can both run caller code.
                    guard !cancellation.hasRunOut else { return nil }
                    // Closed vertices and superseded offers have no matching priority.
                    guard let index = openPriorities.index(forKey: popped.vertex),
                        !cancellation.hasRunOut, openPriorities[index].value == popped.totalCost
                    else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    openPriorities.remove(at: index)
                    return cancellation.hasRunOut ? nil : popped.vertex
                }
                return nil
            }

            @inlinable
            mutating func expand(_ current: Vertex) {
                let cancellation = configuration.cancellation
                observation?.receive(.vertexExamined(current))
                guard !cancellation.hasRunOut else { return }

                let currentG = labels.distance(to: current)
                @inline(__always) func scan(_ edges: some Sequence<Edge>) {
                    for edge in edges {
                        guard !cancellation.hasRunOut else { return }
                        observation?.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return }

                        guard let neighbor = graph.destination(of: edge) else { continue }

                        if let newCost = configuration.relax(from: current, at: currentG, via: edge, to: neighbor, in: graph, updating: &labels) {
                            // An admissible but inconsistent heuristic can expand a vertex before its best g-score is known.
                            // Reopen it so this improvement can reach its successors.
                            enqueue(neighbor, at: .finite(newCost))
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: newCost)))
                        } else {
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeNotRelaxed(edge))
                        }
                    }
                }
                if let rows = configuration.rows {
                    scan(rows.edges(of: current, in: graph, cancellation: cancellation))
                } else {
                    scan(graph.outgoingEdges(of: current))
                }

                guard !cancellation.hasRunOut else { return }
                observation?.receive(.vertexFinished(current))
            }
        }
    }

    extension AStarVisits.Iterator: IteratorProtocol {}

    extension AStarVisits: Sequence {
        @inlinable
        public func makeIterator() -> Iterator {
            makeIterator(observation: nil)
        }
    }

    extension AStarVisits.PriorityItem: Sendable where Vertex: Sendable, FScore: Sendable {}

    extension AStarVisits.PriorityItem: Equatable {
        @inlinable
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.totalCost == rhs.totalCost
        }
    }

    extension AStarVisits.PriorityItem: Comparable {
        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.totalCost < rhs.totalCost
        }
    }

    extension AStarVisits.Visit {
        /// The distance to the current vertex.
        @inlinable
        public func currentDistance() -> Weight {
            switch gScore(of: currentVertex) {
                case .finite(let value):
                    return value
                case .infinite:
                    assertionFailure("The currently examined vertex should always be reachable")
                    return .zero
            }
        }

        /// The best known distance to a vertex, infinite when the search has not reached it.
        @inlinable
        public func gScore(of vertex: Vertex) -> GScore {
            snapshot.distance(to: vertex, property: gScoreProperty)
        }

        /// The last edge of the best known route to a vertex, or `nil` for the source and for vertices not reached yet.
        @inlinable
        public func predecessorEdge(of vertex: Vertex) -> Edge? {
            snapshot.predecessor(of: vertex, property: predecessorEdgeProperty)
        }

        /// The distance (g-score) from ``source`` to `vertex`. Alias of ``gScore(of:)`` provided
        /// for ``ShortestPathResult`` conformance.
        @inlinable
        public func distance(to vertex: Vertex) -> Cost<Weight> {
            gScore(of: vertex)
        }
    }

    extension AStarVisits.Visit: ShortestPathResult {}

    /// A heuristic function for A* search.
    ///
    /// Heuristics provide estimates of the cost from a given vertex to the goal,
    /// helping A* find optimal paths more efficiently than uninformed search algorithms.
    public struct Heuristic<Graph: Graphs.Graph, EstimatedCost> {
        /// Estimates the remaining cost from a vertex to the goal.
        public let estimatedCost: (Graph.VertexDescriptor, Graph) -> EstimatedCost

        /// Creates a heuristic from an estimate of the remaining cost from a vertex to the goal.
        @inlinable
        public init(estimatedCost: @escaping (Graph.VertexDescriptor, Graph) -> EstimatedCost) {
            self.estimatedCost = estimatedCost
        }
    }

    extension Heuristic {
        /// Takes the tighter of two lower bounds for the same goal and cost.
        /// Preserves admissibility and consistency when both inputs have those properties.
        @inlinable
        public func maximum(with other: Self) -> Self where EstimatedCost: Comparable {
            Self { vertex, graph in max(estimatedCost(vertex, graph), other.estimatedCost(vertex, graph)) }
        }

        /// Creates a uniform heuristic that returns the same value for all vertices.
        ///
        /// - Parameter value: The constant value to return for all vertices
        /// - Returns: A uniform heuristic
        @inlinable
        public static func uniform(_ value: EstimatedCost) -> Self {
            .init { _, _ in
                value
            }
        }

        /// Creates a distance-based heuristic using a distance algorithm.
        ///
        /// - Parameters:
        ///   - destination: The target vertex
        ///   - distance: The distance algorithm to use
        /// - Returns: A distance-based heuristic
        @inlinable
        public static func distance(
            to destination: Graph.VertexDescriptor,
            using distance: DistanceAlgorithm<Graph.VertexDescriptor, EstimatedCost>
        ) -> Self {
            .init { vertex, _ in
                distance.calculateDistance(vertex, destination)
            }
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        extension GridGraph.Vertex {
            @inlinable
            func axisDistances(to other: Self) -> (x: UInt, y: UInt) {
                // The larger coordinate minus the smaller always fits in UInt.
                // Keep all the bits even when the difference exceeds Int.max.
                func distance(_ a: Int, _ b: Int) -> UInt {
                    UInt(bitPattern: max(a, b) &- min(a, b))
                }
                return (distance(x, other.x), distance(y, other.y))
            }
        }

        extension Heuristic where Graph.VertexDescriptor == GridGraph.Vertex {
            /// Counts the horizontal and vertical steps to the goal, ignoring obstacles.
            /// Returns `UInt.max` if the number of steps exceeds it.
            /// Use with `.unit` on a four-neighbor grid. A unit-cost diagonal can make this an overestimate.
            @inlinable
            public static func manhattanDistance(to destination: GridGraph.Vertex) -> Self where EstimatedCost == UInt {
                .init { cell, _ in
                    let distance = cell.axisDistances(to: destination)
                    let (steps, overflow) = distance.x.addingReportingOverflow(distance.y)
                    return overflow ? .max : steps
                }
            }

            /// Measures straight-line distance to the goal in grid units.
            /// For A*, each move must cost at least the straight-line distance it covers.
            @inlinable
            public static func euclideanDistance(to destination: GridGraph.Vertex) -> Self where EstimatedCost == Double {
                .init { cell, _ in
                    let distance = cell.axisDistances(to: destination)
                    let dx = Double(distance.x)
                    let dy = Double(distance.y)
                    return (dx * dx + dy * dy).squareRoot()
                }
            }
        }
    #endif

    extension Heuristic where Graph: PropertyGraph {
        /// Creates a Euclidean distance heuristic for vertices with coordinate properties.
        ///
        /// - Parameters:
        ///   - destination: The target vertex
        ///   - coordinates: A function that extracts coordinates from vertex properties
        /// - Returns: A Euclidean distance heuristic
        @inlinable
        public static func euclideanDistance<Coordinate: SIMD>(
            to destination: Graph.VertexDescriptor,
            of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
        ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint {
            .init { vertex, graph in
                DistanceAlgorithm.euclidean { coordinates(graph[$0]) }.calculateDistance(vertex, destination)
            }
        }

        /// Creates a Manhattan distance heuristic for vertices with coordinate properties.
        ///
        /// - Parameters:
        ///   - destination: The target vertex
        ///   - coordinates: A function that extracts coordinates from vertex properties
        /// - Returns: A Manhattan distance heuristic
        @inlinable
        public static func manhattanDistance<Coordinate: SIMD>(
            to destination: Graph.VertexDescriptor,
            of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
        ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint {
            .init { vertex, graph in
                DistanceAlgorithm.manhattan { coordinates(graph[$0]) }.calculateDistance(vertex, destination)
            }
        }
    }

    extension AStarVisits: AlgorithmObservationSequence {}
#endif
