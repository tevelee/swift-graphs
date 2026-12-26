import DequeModule
import HashTreeCollections

/// The visits of a ``BreadthFirstSearch``, one for each vertex, nearest first. The search advances as you read them.
///
/// - Complexity: O(V + E) for all visits, where V is the number of vertices and E is the number of edges
public struct BreadthFirstSearchVisits<Graph: IncidenceGraph> where Graph.VertexDescriptor: Hashable {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor
    /// The events reported while the search advances.
    public typealias Event = BreadthFirstSearch<Graph>.Event

    /// The distance from the source vertex.
    public enum Distance: Sendable {
        /// The vertex is unreachable.
        case unreachable
        /// The vertex is reachable at the given depth.
        case reachable(depth: UInt)
    }

    @usableFromInline
    enum Color: Equatable, Sendable {
        case white  // Undiscovered
        case gray  // Discovered but not fully processed
        case black  // Fully processed
    }

    @usableFromInline
    struct Discovery {
        @usableFromInline let depth: UInt
        @usableFromInline let predecessor: Edge?
        @usableFromInline var color: Color = .gray

        @inlinable init(depth: UInt, predecessor: Edge?) {
            self.depth = depth
            self.predecessor = predecessor
        }
    }

    /// A snapshot policy may allow different continuations from the same vertex.
    /// Keep a tree per root, sharing unchanged branches with retained snapshots.
    @usableFromInline
    struct Forest {
        @usableFromInline var winners: TreeDictionary<Vertex, Vertex> = .init()
        @usableFromInline var rows: TreeDictionary<Vertex, TreeDictionary<Vertex, Discovery>> = .init()
        @usableFromInline var count = 0

        @inlinable init() {}
    }

    /// Retained visits share the unchanged branches of the discovery table.
    @usableFromInline
    struct Discoveries: PropertyMap {
        @usableFromInline var vertices: TreeDictionary<Vertex, Discovery> = .init()

        @usableFromInline var forest: Forest?

        @inlinable init() {}

        // Prefer the active root's own history. For a vertex only seen by another
        // root, read that root's entire chain, even if the two trees intersect.
        @inlinable
        func otherTree(
            for destination: Vertex,
            unless cancelled: @autoclosure () -> Bool = false
        ) -> (root: Vertex, vertices: TreeDictionary<Vertex, Discovery>)? {
            guard let forest, !cancelled(), vertices[destination] == nil,
                !cancelled(), let root = forest.winners[destination], !cancelled()
            else { return nil }
            return (root, forest.rows[root] ?? vertices)
        }

        @inlinable func tree(for destination: Vertex) -> TreeDictionary<Vertex, Discovery> {
            otherTree(for: destination)?.vertices ?? vertices
        }

        @inlinable subscript(vertex: Vertex) -> VertexPropertyValues {
            var properties = VertexPropertyValues()
            if let discovery = tree(for: vertex)[vertex] {
                properties[DistanceProperty.self] = .reachable(depth: discovery.depth)
                properties[PredecessorEdgeProperty<Edge>.self] = discovery.predecessor
                properties[ColorProperty.self] = discovery.color
            }
            return properties
        }
    }

    /// A visited vertex with its depth and the route that reached it.
    public struct Visit {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Starting vertex of this route.
        public let source: Vertex
        /// The current vertex being examined.
        public let currentVertex: Vertex
        /// The distance property type.
        public let distanceProperty: any VertexProperty<Distance>.Type
        /// The predecessor edge property type.
        public let predecessorEdgeProperty: any VertexProperty<Edge?>.Type
        /// The property map containing distances and predecessors.
        public var propertyMap: any PropertyMap<Vertex, VertexPropertyValues> {
            switch storage {
                case .discoveries(let discoveries): discoveries
                case .properties(let properties): properties
            }
        }

        @usableFromInline enum Storage {
            case discoveries(Discoveries)
            case properties(any PropertyMap<Vertex, VertexPropertyValues>)
        }
        @usableFromInline let storage: Storage

        @inlinable init(source: Vertex, currentVertex: Vertex, discoveries: Discoveries) {
            self.source = source
            self.currentVertex = currentVertex
            self.distanceProperty = DistanceProperty.self
            self.predecessorEdgeProperty = PredecessorEdgeProperty<Edge>.self
            self.storage = .discoveries(discoveries)
        }

        /// Creates a new result.
        @inlinable
        init(
            source: Vertex,
            currentVertex: Vertex,
            distanceProperty: any VertexProperty<Distance>.Type,
            predecessorEdgeProperty: any VertexProperty<Edge?>.Type,
            propertyMap: any PropertyMap<Vertex, VertexPropertyValues>
        ) {
            self.source = source
            self.currentVertex = currentVertex
            self.distanceProperty = distanceProperty
            self.predecessorEdgeProperty = predecessorEdgeProperty
            self.storage = .properties(propertyMap)
        }
    }

    @usableFromInline
    enum ColorProperty: VertexProperty {
        @usableFromInline
        static var defaultValue: Color { .white }
    }

    @usableFromInline
    enum DistanceProperty: VertexProperty {
        @usableFromInline
        static var defaultValue: Distance { .unreachable }
    }

    @usableFromInline
    let graph: Graph
    @usableFromInline
    let source: Vertex
    @usableFromInline
    let observation: AlgorithmObservation<Event>?
    @usableFromInline
    let shouldTraverse: ((BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool)?

    @usableFromInline var rows: SearchRows<Graph>?
    @usableFromInline var discoveryLimit: Int?
    @usableFromInline var expansions = SearchBudget()

    /// Creates a new breadth-first search algorithm instance.
    ///
    /// - Parameters:
    ///   - graph: The graph to search in.
    ///   - source: The source vertex.
    @inlinable
    public init(
        on graph: Graph,
        from source: Vertex
    ) {
        self.graph = graph
        self.source = source
        self.observation = nil
        self.shouldTraverse = nil
    }

    @inlinable
    init(
        on graph: Graph,
        from source: Vertex,
        observation: AlgorithmObservation<Event>? = nil,
        shouldTraverse: ((BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool)? = nil
    ) {
        self.graph = graph
        self.source = source
        self.observation = observation
        self.shouldTraverse = shouldTraverse
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    ///
    /// Repeated policies are evaluated in attachment order and short-circuit on
    /// the first rejection.
    @inlinable
    public func allowingTraversal(
        _ predicate: @escaping (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool
    ) -> Self {
        let earlier = shouldTraverse
        var copy = Self(
            on: graph,
            from: source,
            observation: observation,
            shouldTraverse: { candidate in
                (earlier?(candidate) ?? true) && predicate(candidate)
            }
        )
        copy.rows = rows
        copy.discoveryLimit = discoveryLimit
        copy.expansions = expansions
        return copy
    }

    /// Creates an iterator for the breadth-first search.
    ///
    /// - Parameter observation: An optional observation of the algorithm's progress.
    /// - Returns: An iterator for the search.
    @inlinable
    public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
        let combined = self.observation.map { $0.followed(by: observation) } ?? observation
        let empty = discoveryLimit == 0 || expansions.remaining == 0
        var iterator = Iterator(graph: graph, source: source, observation: empty ? nil : combined, shouldTraverse: shouldTraverse)
        iterator.rows = rows
        iterator.discoveryLimit = discoveryLimit
        iterator.expansions = expansions
        return iterator
    }

    /// An iterator for breadth-first search.
    public struct Iterator {
        @usableFromInline var finished = false
        @usableFromInline
        let graph: Graph
        @usableFromInline
        let source: Vertex
        @usableFromInline
        let observation: AlgorithmObservation<Event>?
        @usableFromInline
        let shouldTraverse: ((BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool)?
        @usableFromInline
        var queue: Deque<Vertex> = .init()

        @usableFromInline var pendingOrigins: Deque<Vertex>?
        @usableFromInline var origins: [Vertex: Vertex]?
        @usableFromInline var discoveries = Discoveries()
        @usableFromInline var rows: SearchRows<Graph>?
        @usableFromInline var discoveryLimit: Int?
        @usableFromInline var expansions = SearchBudget()

        /// Creates a new iterator.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in.
        ///   - source: The source vertex.
        ///   - observation: An optional observation.
        ///   - shouldTraverse: An optional policy for candidate tree edges.
        @inlinable
        init(
            graph: Graph,
            source: Vertex,
            observation: AlgorithmObservation<Event>? = nil,
            shouldTraverse: ((BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool)? = nil
        ) {
            self.graph = graph
            self.source = source
            self.observation = observation
            self.shouldTraverse = shouldTraverse

            enqueueRoot(source)
        }

        @inlinable
        mutating func enqueueRoot(_ root: Vertex) {
            guard !graph.hasRunOut else { return }
            discoveries.vertices[root] = Discovery(depth: 0, predecessor: nil)
            guard !graph.hasRunOut else { return }
            queue.append(root)
            observation?.receive(.vertexDiscovered(root))
        }

        @inlinable
        mutating func seedAdditionalRoots(_ roots: ArraySlice<Vertex>, separatingOrigins: Bool) {
            origins = [source: source]
            for root in roots {
                if graph.hasRunOut || discoveries.vertices.count == discoveryLimit { break }
                guard discoveries.vertices[root] == nil else { continue }
                origins?[root] = root
                enqueueRoot(root)
            }
            guard separatingOrigins, queue.count > 1, !graph.hasRunOut else { return }
            var forest = Forest()
            for root in queue {
                if graph.hasRunOut { return }
                forest.winners[root] = root
                forest.rows[root] = [root: Discovery(depth: 0, predecessor: nil)]
            }
            forest.count = queue.count
            discoveries.forest = forest
            pendingOrigins = queue
            origins = nil
        }

        // A discovery limit drains the queue while skipping further edge examinations.
        @inlinable var exhausted: Bool { queue.isEmpty && discoveryCount != discoveryLimit }

        @inlinable var discoveryCount: Int { discoveries.forest?.count ?? discoveries.vertices.count }

        @inlinable mutating func recordDiscovery(_ vertex: Vertex, from origin: Vertex) {
            if pendingOrigins != nil {
                pendingOrigins?.append(origin)
                discoveries.forest?.count += 1
                if discoveries.forest?.winners[vertex] == nil {
                    discoveries.forest?.winners[vertex] = origin
                }
            } else {
                origins?[vertex] = origin
            }
        }

        @inlinable
        func discoveredPath(to vertex: Vertex) -> Path<Vertex, Edge>? {
            Path(from: source, to: vertex, in: graph, limit: discoveries.vertices.count) {
                discoveries.vertices[$0]?.predecessor
            }
        }

        // A named destination has a shortest path on discovery. Expanding
        // the boundary layer would read moves beyond the schedule's horizon.
        @inlinable
        mutating func path(to destination: Vertex, withinHops limit: UInt) -> Path<Vertex, Edge>? {
            while !graph.hasRunOut {
                if discoveries.vertices[destination] != nil { return discoveredPath(to: destination) }
                guard let vertex = queue.first, let visit = discoveries.vertices[vertex],
                    visit.depth < limit, next() != nil
                else { return nil }
            }
            return nil
        }

        /// The next queued vertex already has a shortest predecessor chain. Avoid asking
        /// a lazy graph for its successors when no observer needs the final visit.
        @inlinable
        mutating func firstPath(until isGoal: (Vertex) -> Bool) -> Path<Vertex, Edge>? {
            while !graph.hasRunOut, discoveryLimit != 0, expansions.remaining != 0, let vertex = queue.first {
                if observation != nil {
                    guard next() != nil, !graph.hasRunOut else { return nil }
                }
                if isGoal(vertex) { return graph.hasRunOut ? nil : discoveredPath(to: vertex) }
                if observation == nil { _ = next() }
            }
            return nil
        }

        /// The queue holds one complete layer at each boundary. An interrupted
        /// expansion cannot establish every predecessor of the next layer.
        @inlinable
        mutating func closestGoals(
            matching condition: ((Vertex) -> Bool)?,
            onVisit: (Visit) -> Void,
            onNextLevelEdge: (Vertex, Vertex, Edge) -> Void
        ) -> [Vertex]? {
            while !queue.isEmpty {
                if let condition {
                    var goals: [Vertex] = []
                    for vertex in queue {
                        guard !graph.hasRunOut else { return nil }
                        if condition(vertex) { goals.append(vertex) }
                    }
                    if !goals.isEmpty { return graph.hasRunOut ? nil : goals }
                }
                for _ in 0 ..< queue.count {
                    guard discoveryCount != discoveryLimit,
                        let visit = advance(recordingTies: true, onNextLevelEdge: onNextLevelEdge),
                        discoveryCount != discoveryLimit, !graph.hasRunOut
                    else { return nil }
                    onVisit(visit)
                }
            }
            return []
        }

        /// Gets the next result from the search.
        ///
        /// - Returns: The next result, or `nil` if the search is complete.
        @inlinable
        public mutating func next() -> Visit? {
            guard !finished else { return nil }
            let visit = advance(recordingTies: false, onNextLevelEdge: { _, _, _ in })
            if visit == nil { finished = true }
            return visit
        }

        @inlinable
        mutating func advance(recordingTies: Bool, onNextLevelEdge: (Vertex, Vertex, Edge) -> Void) -> Visit? {
            while !graph.hasRunOut, discoveryLimit != 0, expansions.take(), let current = queue.popFirst() {
                let origin = pendingOrigins?.popFirst() ?? origins?[current] ?? source
                let cancellation = GraphCancellation(Graph.self)
                // Keep the active tree in one place during expansion so writes can
                // reuse its storage unless a caller retained an earlier snapshot.
                if let active = discoveries.forest?.rows.updateValue(.init(), forKey: origin) {
                    discoveries.vertices = active
                }
                guard !cancellation.hasRunOut else { return nil }
                expand(current, from: origin, cancellation: cancellation, recordingTies: recordingTies, onNextLevelEdge: onNextLevelEdge)
                guard !cancellation.hasRunOut else { return nil }
                if discoveries.forest != nil {
                    discoveries.forest?.rows[origin] = discoveries.vertices
                    guard !cancellation.hasRunOut else { return nil }
                    guard discoveries.forest?.winners[current] == origin else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                }
                return Visit(source: origin, currentVertex: current, discoveries: discoveries)
            }
            return nil
        }

        @inlinable mutating func expand(
            _ current: Vertex,
            from origin: Vertex,
            cancellation: GraphCancellation,
            recordingTies: Bool,
            onNextLevelEdge: (Vertex, Vertex, Edge) -> Void
        ) {
            observation?.receive(.vertexExamined(current))
            guard !cancellation.hasRunOut else { return }

            var currentDiscovery = discoveries.vertices[current]!
            guard !cancellation.hasRunOut else { return }
            let nextDepth = currentDiscovery.depth + 1
            func scan(_ edges: some Sequence<Edge>) {
                for edge in edges {
                    guard !cancellation.hasRunOut else { return }
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut else { return }

                    guard let destination = graph.destination(of: edge) else { continue }

                    guard !cancellation.hasRunOut else { return }
                    let discovery = discoveries.vertices[destination]
                    guard !cancellation.hasRunOut else { return }
                    let destinationColor: Color = discovery?.color ?? .white

                    if destinationColor == .white || (recordingTies && discovery?.depth == nextDepth) {
                        let allowed =
                            shouldTraverse?(
                                .init(
                                    from: current,
                                    to: destination,
                                    via: edge,
                                    context: Visit(source: origin, currentVertex: current, discoveries: discoveries)
                                )
                            ) ?? true
                        guard !cancellation.hasRunOut else { return }
                        if allowed { onNextLevelEdge(current, destination, edge) } else if destinationColor == .white { continue }
                    }
                    guard !cancellation.hasRunOut else { return }
                    switch destinationColor {
                        case .white:
                            // Tree edge - first time discovering this vertex
                            recordDiscovery(destination, from: origin)
                            guard !cancellation.hasRunOut else { return }
                            discoveries.vertices[destination] = Discovery(depth: nextDepth, predecessor: edge)
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.vertexDiscovered(destination))
                            guard !cancellation.hasRunOut else { return }
                            queue.append(destination)
                            observation?.receive(.treeEdgeTraversed(edge))
                            if let discoveryLimit, discoveryCount == discoveryLimit { return }
                        case .gray:
                            // Non-tree edge to an in-progress vertex
                            observation?.receive(.grayTargetEdgeTraversed(edge))
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.nonTreeEdgeTraversed(edge))
                        case .black:
                            // Non-tree edge to a finished vertex
                            observation?.receive(.blackTargetEdgeTraversed(edge))
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.nonTreeEdgeTraversed(edge))
                    }
                }
            }

            if discoveryLimit == nil || discoveryCount != discoveryLimit {
                if let rows, SearchRows<Graph>.needsReplay {
                    scan(rows.edges(of: current, in: graph, cancellation: cancellation))
                } else {
                    scan(graph.outgoingEdges(of: current))
                }
            }
            guard !cancellation.hasRunOut else { return }
            currentDiscovery.color = .black
            discoveries.vertices[current] = currentDiscovery
            guard !cancellation.hasRunOut else { return }
            observation?.receive(.vertexFinished(current))

        }
    }
}

extension BreadthFirstSearchVisits.Iterator: IteratorProtocol {}

extension BreadthFirstSearchVisits: Sequence {
    @inlinable
    public func makeIterator() -> Iterator {
        makeIterator(observation: nil)
    }
}

extension BreadthFirstSearchVisits.Visit {
    /// Gets the current depth.
    ///
    /// - Returns: The current depth.
    @inlinable
    public func depth() -> UInt {
        switch depth(of: currentVertex) {
            case .reachable(let distance):
                return distance
            case .unreachable:
                assertionFailure("The currently examined vertex should always be reachable")
                return 0
        }
    }

    /// Gets the depth of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The depth of the vertex.
    @inlinable
    public func depth(of vertex: Vertex) -> BreadthFirstSearchVisits.Distance {
        switch storage {
            case .discoveries(let discoveries): discoveries.tree(for: vertex)[vertex].map { .reachable(depth: $0.depth) } ?? .unreachable
            case .properties(let properties): properties[vertex][distanceProperty]
        }
    }

    /// Gets the predecessor of a vertex.
    ///
    /// - Parameters:
    ///   - vertex: The vertex.
    ///   - graph: The graph.
    /// - Returns: The predecessor vertex, if one exists.
    @inlinable
    public func predecessor(of vertex: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex? {
        predecessorEdge(of: vertex).flatMap(graph.source)
    }

    /// Gets the predecessor edge of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The predecessor edge, if one exists.
    @inlinable
    public func predecessorEdge(of vertex: Vertex) -> Edge? {
        switch storage {
            case .discoveries(let discoveries): discoveries.tree(for: vertex)[vertex]?.predecessor
            case .properties(let properties): properties[vertex][predecessorEdgeProperty]
        }
    }

    /// Checks if there is a path to a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: `true` if there is a path, `false` otherwise.
    @inlinable
    public func hasPath(to vertex: Vertex) -> Bool {
        depth(of: vertex) != .unreachable
    }

    /// Use one tree for the whole walk so a shared intermediate vertex cannot change roots.
    @inlinable
    func withChain<Output>(
        to destination: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>,
        _ body: (Vertex, (Vertex) -> Edge?) -> Output
    ) -> Output {
        switch storage {
            case .discoveries(let discoveries):
                if let other = discoveries.otherTree(for: destination, unless: graph.hasRunOut) {
                    return body(other.root) { other.vertices[$0]?.predecessor }
                }
                return body(source) { discoveries.vertices[$0]?.predecessor }
            case .properties(let properties):
                return body(source) { properties[$0][predecessorEdgeProperty] }
        }
    }

    /// Gets the vertices to a destination.
    ///
    /// - Parameters:
    ///   - destination: The destination vertex.
    ///   - graph: The graph.
    /// - Returns: The vertices to the destination, or an empty array if no valid route is available.
    @inlinable
    public func vertices(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [Vertex] {
        withChain(to: destination, in: graph) { root, predecessor in
            graph.predecessorPath(from: root, to: destination, including: root, same: ==, predecessor: predecessor) { vertex, _ in vertex }
        }
    }

    /// Gets the edges to a destination.
    ///
    /// - Parameters:
    ///   - destination: The destination vertex.
    ///   - graph: The graph.
    /// - Returns: The edges to the destination, or an empty array if no valid route is available.
    @inlinable
    public func edges(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge] {
        withChain(to: destination, in: graph) { root, predecessor in
            graph.predecessorPath(from: root, to: destination, same: ==, predecessor: predecessor) { _, edge in edge }
        }
    }

    /// Gets the path to a destination.
    ///
    /// - Parameters:
    ///   - destination: The destination vertex.
    ///   - graph: The graph.
    /// - Returns: The path to the destination, or nil if no valid route is available.
    @inlinable
    public func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Path<Vertex, Edge>? {
        withChain(to: destination, in: graph) { root, predecessor in
            Path(
                steps: graph.predecessorPath(from: root, to: destination, including: (root, nil), same: ==, predecessor: predecessor) { ($0, $1) }
            )
        }
    }
}

extension BreadthFirstSearchVisits.Distance: Equatable {
    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case (.unreachable, .unreachable):
                return true
            case (.reachable(let lhsDepth), .reachable(let rhsDepth)):
                return lhsDepth == rhsDepth
            default:
                return false
        }
    }
}

extension BreadthFirstSearchVisits.Distance: Comparable {
    @inlinable
    public static func < (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case (.unreachable, _): false
            case (_, .unreachable): true
            case (.reachable(let lhsValue), .reachable(let rhsValue)): lhsValue < rhsValue
        }
    }
}

extension BreadthFirstSearchVisits.Distance {
    /// Adds an amount to a distance.
    ///
    /// - Parameters:
    ///   - distance: The distance.
    ///   - amount: The amount to add.
    /// - Returns: The new distance.
    @inlinable
    public static func + (distance: Self, amount: UInt) -> Self {
        switch distance {
            case .unreachable: .unreachable
            case .reachable(let depth): .reachable(depth: depth + amount)
        }
    }
}

extension BreadthFirstSearchVisits.Distance: ExpressibleByIntegerLiteral {
    @inlinable
    public init(integerLiteral value: UInt) {
        self = .reachable(depth: value)
    }
}

extension BreadthFirstSearchVisits.Distance: ExpressibleByNilLiteral {
    @inlinable
    public init(nilLiteral: ()) {
        self = .unreachable
    }
}

extension BreadthFirstSearchVisits: AlgorithmObservationSequence {}
