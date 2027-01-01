import HashTreeCollections
import OrderedCollections

/// The visits of a ``DepthFirstSearch``, one each time a vertex finishes. The search advances as you read them.
///
/// - Complexity: O(V + E) for all visits by default. A bounded search that reopens vertices
///   can examine their outgoing edges again at each shallower depth.
public struct DepthFirstSearchVisits<Graph: IncidenceGraph> where Graph.VertexDescriptor: Hashable {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor
    /// The events reported while the search advances.
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The discovery and finish time of a vertex in DFS.
    public enum Time: Sendable {
        /// The vertex has not been discovered yet.
        case undiscovered
        /// The vertex was discovered at the given time.
        case discovered(UInt)
        /// The vertex was finished at the given time.
        case finished(UInt)
    }

    /// The color of a vertex in DFS (used for cycle detection).
    public enum Color: Sendable {
        /// Undiscovered vertex.
        case white
        /// Discovered but not fully processed vertex.
        case gray
        /// Fully processed vertex.
        case black
    }

    /// Store the four DFS labels together. Retained visits share unchanged
    /// branches, and only explicit property map reads build a property bag.
    @usableFromInline
    struct Visits: PropertyMap {
        @usableFromInline
        struct Record {
            @usableFromInline let discovery: UInt
            @usableFromInline var finish: UInt?
            @usableFromInline let depth: Int
            @usableFromInline let predecessor: Edge?

            @inlinable init(discovery: UInt, depth: Int, predecessor: Edge?) {
                self.discovery = discovery
                self.depth = depth
                self.predecessor = predecessor
            }
        }

        @usableFromInline var vertices: TreeDictionary<Vertex, Record> = .init()

        @inlinable init() {}

        @inlinable subscript(vertex: Vertex) -> VertexPropertyValues {
            var values = VertexPropertyValues()
            if let record = vertices[vertex] {
                values[DiscoveryTimeProperty.self] = .discovered(record.discovery)
                if let finish = record.finish { values[FinishTimeProperty.self] = .finished(finish) }
                values[DepthProperty.self] = record.depth
                if let edge = record.predecessor { values[PredecessorEdgeProperty<Edge>.self] = edge }
            }
            return values
        }
    }

    /// The result of a depth-first search iteration.
    public struct Visit {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Starting vertex of this route.
        public let source: Vertex
        /// The vertex that the search reached in this step.
        public let currentVertex: Vertex
        /// Property key for the discovery time.
        public let discoveryTimeProperty: any VertexProperty<Time>.Type
        /// Property key for the finish time.
        public let finishTimeProperty: any VertexProperty<Time>.Type
        /// Property key for the incoming tree edge.
        public let predecessorEdgeProperty: any VertexProperty<Edge?>.Type
        /// Property key for the tree depth.
        public let depthProperty: any VertexProperty<Int?>.Type
        /// Vertex properties at the time of this visit.
        public var propertyMap: any PropertyMap<Vertex, VertexPropertyValues> {
            switch storage {
                case .visits(let visits): visits
                case .properties(let properties): properties
            }
        }

        @usableFromInline enum Storage {
            case visits(Visits)
            case properties(any PropertyMap<Vertex, VertexPropertyValues>)
        }
        @usableFromInline let storage: Storage

        /// Creates a new result.
        ///
        /// - Parameters:
        ///   - source: The source vertex.
        ///   - currentVertex: The current vertex being examined.
        ///   - discoveryTimeProperty: The discovery time property type.
        ///   - finishTimeProperty: The finish time property type.
        ///   - predecessorEdgeProperty: The predecessor edge property type.
        ///   - depthProperty: The depth property type.
        ///   - propertyMap: The property map containing vertex data.
        @inlinable
        init(
            source: Vertex,
            currentVertex: Vertex,
            discoveryTimeProperty: any VertexProperty<Time>.Type,
            finishTimeProperty: any VertexProperty<Time>.Type,
            predecessorEdgeProperty: any VertexProperty<Edge?>.Type,
            depthProperty: any VertexProperty<Int?>.Type,
            propertyMap: any PropertyMap<Vertex, VertexPropertyValues>
        ) {
            self.source = source
            self.currentVertex = currentVertex
            self.discoveryTimeProperty = discoveryTimeProperty
            self.finishTimeProperty = finishTimeProperty
            self.predecessorEdgeProperty = predecessorEdgeProperty
            self.depthProperty = depthProperty
            self.storage = .properties(propertyMap)
        }

        @inlinable
        init(source: Vertex, currentVertex: Vertex, visits: Visits) {
            self.source = source
            self.currentVertex = currentVertex
            self.discoveryTimeProperty = DiscoveryTimeProperty.self
            self.finishTimeProperty = FinishTimeProperty.self
            self.predecessorEdgeProperty = PredecessorEdgeProperty<Edge>.self
            self.depthProperty = DepthProperty.self
            self.storage = .visits(visits)
        }
    }

    @usableFromInline
    enum DiscoveryTimeProperty: VertexProperty {
        @usableFromInline static var defaultValue: Time { .undiscovered }
    }

    @usableFromInline
    enum FinishTimeProperty: VertexProperty {
        @usableFromInline static var defaultValue: Time { .undiscovered }
    }

    @usableFromInline
    enum DepthProperty: VertexProperty {
        @usableFromInline static var defaultValue: Int? { nil }
    }

    /// A frame in the DFS stack.
    @usableFromInline struct DepthFirstFrame {
        /// The vertex in this frame.
        @usableFromInline
        let vertex: Vertex
        /// Whether this is the first visit to the vertex.
        @usableFromInline
        var isFirstVisit: Bool
        /// The depth of the vertex in the DFS tree.
        @usableFromInline
        let depth: Int

        @usableFromInline
        var discoveryTime: UInt = 0
        @usableFromInline
        var edges: Graph.OutgoingEdges.Iterator?
        @usableFromInline
        var examinedEdges: IndexingIterator<[Edge]>?

        @inlinable
        init(vertex: Vertex, isFirstVisit: Bool, depth: Int) {
            self.vertex = vertex
            self.isFirstVisit = isFirstVisit
            self.depth = depth
        }
    }

    /// The graph to search in.
    @usableFromInline
    let graph: Graph
    /// The source vertex.
    @usableFromInline
    let source: Vertex
    @usableFromInline
    let observation: AlgorithmObservation<Event>?
    @usableFromInline var strategy: DepthFirstSearch<Graph>

    /// Creates a depth-first search starting at the source.
    @inlinable
    public init(on graph: Graph, from source: Vertex) {
        self.init(on: graph, from: source, observation: nil, strategy: .dfs())
    }

    @inlinable
    init(on graph: Graph, from source: Vertex, observation: AlgorithmObservation<Event>?, strategy: DepthFirstSearch<Graph>) {
        self.graph = graph
        self.source = source
        self.observation = observation
        self.strategy = strategy
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        var copy = self
        copy.strategy = strategy.allowingTraversal(predicate)
        return copy
    }

    /// Creates an iterator for the depth-first search.
    ///
    /// - Parameter observation: An optional observation of the algorithm's progress.
    /// - Returns: An iterator for the search.
    @inlinable
    public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
        let combined = self.observation.map { $0.followed(by: observation) } ?? observation
        var iterator = Iterator(graph: graph, source: source, observation: combined, shouldTraverse: strategy.shouldTraverse)
        iterator.forest.budget = strategy.budget
        iterator.forest.rows = strategy.rows ?? (strategy.reopeningDepth == nil ? nil : .forReopening())
        if let limit = strategy.reopeningDepth { iterator.forest.depthBound = .init(limit) }
        return iterator
    }

    /// One pass over a sequence of roots. A parent resumes its outgoing edges
    /// after a child finishes, so only ancestors are active at edge classification.
    @usableFromInline
    struct Forest {
        @usableFromInline
        enum Visit {
            case active(depth: Int)
            case finished(discoveryTime: UInt)
        }

        @usableFromInline
        enum Step {
            case discovered(Vertex, via: Edge?, depth: Int)
            case finished(Vertex)
        }

        /// Only candidates shallower than a depth already reached can reopen a vertex.
        @usableFromInline
        struct DepthBound {
            @usableFromInline var limit: Int
            @usableFromInline var depths = SparsePropertyMap<Vertex, Int>()
            @usableFromInline var encounteredCutoff = false
            @usableFromInline var deepestRecorded = 0

            @inlinable
            init(_ limit: Int) { self.limit = limit }
        }

        // Reopening a vertex and starting another root both need the original row.
        // Each traversal keeps its own cursor stack, independent of the depth policy.
        @usableFromInline var rows: SearchRows<Graph>?
        @usableFromInline var cursors: [SearchRows<Graph>.Edges] = []

        @usableFromInline let cancellation = GraphCancellation(Graph.self)
        @usableFromInline var nextInorderEdge: ((inout DepthFirstFrame, Bool) -> Edge?)?
        @usableFromInline var depthBound: DepthBound?
        @usableFromInline let graph: Graph
        @usableFromInline let observation: AlgorithmObservation<Event>?
        @usableFromInline var visits = SparsePropertyMap<Vertex, Visit>()
        @usableFromInline var stack: [DepthFirstFrame] = []
        @usableFromInline var pendingRoot: Vertex?
        @usableFromInline var budget = SearchBudget()
        @usableFromInline var time: UInt = 0

        // Keep offsets into the eager result so appending a child row never copies the parent.
        @usableFromInline var traversalEdges: [Edge] = []
        @usableFromInline var traversalRows: [Range<Int>]?

        @inlinable
        init(graph: Graph, observation: AlgorithmObservation<Event>?) {
            self.graph = graph
            self.observation = observation
        }

        // Use the existing root count estimate, which can be zero for single-pass sources.
        @inlinable
        mutating func reserveVisitCapacity(_ count: Int) {
            if count > 0 { visits.values.reserveCapacity(count) }
        }

        /// Starts an unvisited root after the previous tree has finished.
        @inlinable
        mutating func startTree(at root: Vertex) -> Bool {
            guard visits[root] == nil, !cancellation.hasRunOut else { return false }
            pendingRoot = root
            return true
        }

        @inlinable
        mutating func discover(_ vertex: Vertex, via edge: Edge?) -> Step? {
            guard !cancellation.hasRunOut else { return nil }
            // A shorter route spends another visit even though the vertex is already in visits.
            _ = budget.take()
            time += 1
            let depth = stack.count
            var frame = DepthFirstFrame(vertex: vertex, isFirstVisit: true, depth: depth)
            frame.discoveryTime = time
            stack.append(frame)
            // Vertex hashing and equality can run caller code during a map access.
            visits[vertex] = .active(depth: depth)
            guard !cancellation.hasRunOut else { return nil }
            // Once a deeper vertex exists, even a depth-one visit may update it.
            if let deepestRecorded = depthBound?.deepestRecorded, depth > 1 || deepestRecorded > 1 {
                depthBound?.deepestRecorded = Swift.max(deepestRecorded, depth)
                depthBound?.depths[vertex] = depth
                guard !cancellation.hasRunOut else { return nil }
            }
            observation?.receive(.vertexDiscovered(vertex))
            guard !cancellation.hasRunOut else { return nil }
            observation?.receive(.vertexExamined(vertex))
            guard !cancellation.hasRunOut else { return nil }
            return .discovered(vertex, via: edge, depth: depth)
        }

        // Called immediately after discovery when a bounded tree index must
        // finish the vertex without asking its provider to generate a row.
        @inlinable
        mutating func pruneCurrentVertex() {
            stack[stack.count - 1].isFirstVisit = false
        }

        /// Observed rows are examined in a batch. Classification waits until
        /// the parent resumes, when the child's true color is known.
        @inlinable
        mutating func nextEdge(at index: Int) -> Edge? {
            let exhausted = budget.remaining == 0
            if let nextInorderEdge { return nextInorderEdge(&stack[index], exhausted) }
            guard !exhausted else { return nil }
            if let rows {
                if stack[index].isFirstVisit {
                    stack[index].isFirstVisit = false
                    let outgoing = rows.edges(of: stack[index].vertex, in: graph, cancellation: cancellation)
                    // Examine a copy of the cursor before classification. Without
                    // an observer, pull just enough to find the next child.
                    if let observation {
                        for edge in outgoing {
                            observation.receive(.edgeExamined(edge))
                            if traversalRows != nil { traversalEdges.append(edge) }
                        }
                    }
                    cursors.append(outgoing)
                }
                if let edge = cursors[index].next() { return edge }
                cursors.removeLast()
                return nil
            }
            guard let observation else {
                if stack[index].isFirstVisit {
                    stack[index].isFirstVisit = false
                    let outgoing = graph.outgoingEdges(of: stack[index].vertex)
                    guard !cancellation.hasRunOut else { return nil }
                    stack[index].edges = outgoing.makeIterator()
                }
                return stack[index].edges?.next()
            }
            return nextExaminedEdge(at: index, observation: observation)
        }

        @inlinable
        mutating func nextExaminedEdge(at index: Int, observation: AlgorithmObservation<Event>) -> Edge? {
            if stack[index].isFirstVisit {
                stack[index].isFirstVisit = false
                let outgoing = graph.outgoingEdges(of: stack[index].vertex)
                guard !cancellation.hasRunOut else { return nil }
                let cancellation = self.cancellation
                func examine(into edges: inout [Edge]) -> Bool {
                    for edge in outgoing {
                        guard !cancellation.hasRunOut else { return false }
                        observation.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return false }
                        edges.append(edge)
                    }
                    return true
                }

                if traversalRows != nil {
                    let start = traversalEdges.count
                    guard examine(into: &traversalEdges) else { return nil }
                    traversalRows?.append(start ..< traversalEdges.count)
                } else {
                    var examined: [Edge] = []
                    examined.reserveCapacity(outgoing.underestimatedCount)
                    guard examine(into: &examined) else { return nil }
                    stack[index].examinedEdges = examined.makeIterator()
                }
            }
            if traversalRows != nil {
                if let offset = traversalRows?[index].popFirst() { return traversalEdges[offset] }
                traversalRows?.removeLast()
                return nil
            }
            return stack[index].examinedEdges?.next()
        }

        @inlinable
        mutating func finishCurrentVertex(classifyEdges: Bool) -> Step? {
            let frame = stack.removeLast()
            time += 1
            if classifyEdges { visits[frame.vertex] = .finished(discoveryTime: frame.discoveryTime) }
            guard !cancellation.hasRunOut else { return nil }
            observation?.receive(.vertexFinished(frame.vertex))
            return cancellation.hasRunOut ? nil : .finished(frame.vertex)
        }

        @inlinable
        mutating func advance(
            classifyEdges: Bool = true,
            onBackEdge: (Int, [DepthFirstFrame]) -> Void = { _, _ in },
            // A cross edge leads to a completed subtree. Pass the target discovery time.
            onCrossEdge: (UInt) -> Void = { _ in },
            onIncidence: (Vertex, Edge) -> Void = { _, _ in },
            until stop: (Edge) -> Bool = { _ in false },
            // Some consumers must reject a missing endpoint and retain every
            // resolved incidence, including edges to previously visited vertices.
            untilEndpoint: (Vertex, Edge, Vertex?) -> Bool = { _, _, _ in false },
            untilBackEdge: (Vertex, Edge, Int) -> Bool = { _, _, _ in false },
            allowing: (Vertex, Vertex, Edge) -> Bool
        ) -> Step? {
            if let root = pendingRoot {
                guard budget.remaining != 0 else { return nil }
                pendingRoot = nil
                return discover(root, via: nil)
            }

            while !cancellation.hasRunOut, let index = stack.indices.last {
                let vertex = stack[index].vertex
                let nextEdge = nextEdge(at: index)
                // Cancellation can also make an unfinished iterator return nil.
                guard !cancellation.hasRunOut else { return nil }
                guard let edge = nextEdge else { return finishCurrentVertex(classifyEdges: classifyEdges) }
                // Consumers can stop at one incidence. Observers still see whole rows.
                onIncidence(vertex, edge)
                if stop(edge) || cancellation.hasRunOut { return nil }
                let destination = graph.destination(of: edge)
                guard !cancellation.hasRunOut, !untilEndpoint(vertex, edge, destination) else { return nil }
                guard let destination, classifyEdges || !visits.values.keys.contains(destination) else { continue }
                let visit = classifyEdges ? visits[destination] : nil
                guard !cancellation.hasRunOut else { return nil }
                switch visit {
                    case nil:
                        if let limit = depthBound?.limit, stack.count > limit {
                            depthBound?.encounteredCutoff = true
                            continue
                        }
                        guard allowing(vertex, destination, edge), !cancellation.hasRunOut else { continue }
                        observation?.receive(.treeEdgeTraversed(edge))
                        return discover(destination, via: edge)
                    case .active(let depth):
                        // The target stays at its discovery depth until its frame is popped.
                        if untilBackEdge(destination, edge, depth) { return nil }
                        onBackEdge(depth, stack)
                        guard !cancellation.hasRunOut else { return nil }
                        observation?.receive(.backEdgeTraversed(edge))
                    case .finished(let discoveryTime):
                        let previousDepth = stack.count < (depthBound?.deepestRecorded ?? 0) ? depthBound?.depths[destination] : nil
                        guard !cancellation.hasRunOut else { return nil }
                        if let previousDepth, stack.count < previousDepth {
                            guard allowing(vertex, destination, edge), !cancellation.hasRunOut else { continue }
                            observation?.receive(.treeEdgeTraversed(edge))
                            return discover(destination, via: edge)
                        }
                        if stack[index].discoveryTime < discoveryTime {
                            observation?.receive(.forwardEdgeTraversed(edge))
                        } else {
                            onCrossEdge(discoveryTime)
                            observation?.receive(.crossEdgeTraversed(edge))
                        }
                }
            }
            return nil
        }
    }

    /// An iterator for depth-first search.
    public struct Iterator {
        @usableFromInline var finished = false
        @usableFromInline let source: Vertex
        @usableFromInline let shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?
        @usableFromInline var forest: Forest
        @usableFromInline var visits = Visits()

        @usableFromInline var recordsResults = true

        /// Creates an iterator that starts its first visit when advanced.
        @inlinable
        init(
            graph: Graph,
            source: Vertex,
            observation: AlgorithmObservation<Event>? = nil,
            shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)? = nil
        ) {
            self.source = source
            self.shouldTraverse = shouldTraverse
            self.forest = Forest(graph: graph, observation: observation)
            _ = forest.startTree(at: source)
        }

        @inlinable
        init(
            graph: Graph,
            source: Vertex,
            observation: AlgorithmObservation<Event>?,
            shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?,
            depthBound: Forest.DepthBound,
            recordsResults: Bool
        ) {
            self.init(graph: graph, source: source, observation: observation, shouldTraverse: shouldTraverse)
            forest.depthBound = depthBound
            self.recordsResults = recordsResults || shouldTraverse != nil
        }

        @inlinable
        mutating func advance() -> Forest.Step? {
            // Without events or reopening, only the snapshot map needs finish times.
            let classifyEdges = forest.observation != nil || forest.depthBound != nil
            let step: Forest.Step?
            if let shouldTraverse {
                // Capture only the result metadata for the policy, never the active cursor stack.
                let source = self.source
                let map = visits
                step = forest.advance(classifyEdges: classifyEdges) { from, to, edge in
                    let context = Visit(source: source, currentVertex: from, visits: map)
                    return shouldTraverse(.init(from: from, to: to, via: edge, context: context))
                }
            } else {
                step = forest.advance(classifyEdges: classifyEdges) { _, _, _ in true }
            }
            guard recordsResults else { return step }
            switch step {
                case .discovered(let vertex, let edge, let depth):
                    visits.vertices[vertex] = .init(discovery: forest.time, depth: depth, predecessor: edge)
                case .finished(let vertex):
                    visits.vertices[vertex]?.finish = forest.time
                case nil:
                    break
            }
            return forest.cancellation.hasRunOut ? nil : step
        }

        /// Returns a snapshot when the next vertex finishes.
        @inlinable
        public mutating func next() -> Visit? {
            guard !finished else { return nil }
            while let step = advance() {
                if case .finished(let vertex) = step {
                    return Visit(source: source, currentVertex: vertex, visits: visits)
                }
            }
            finished = true
            return nil
        }
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Visits every tree once without building search snapshots. Report every resolved
    /// incidence, including edges to vertices visited earlier in this traversal.
    @inlinable
    func depthFirstFinishOrder(
        observation: AlgorithmObservation<DepthFirstSearch<Self>.Event>?,
        onDestination: (EdgeDescriptor, VertexDescriptor) -> Void = { _, _ in }
    ) -> [VertexDescriptor] {
        var forest = DepthFirstSearchVisits<Self>.Forest(graph: self, observation: observation)
        guard !forest.cancellation.hasRunOut else { return [] }
        let roots = vertices()
        var order: [VertexDescriptor] = []
        let count = roots.underestimatedCount
        forest.reserveVisitCapacity(count)
        order.reserveCapacity(count)
        for root in roots {
            guard !forest.cancellation.hasRunOut else { return [] }
            guard forest.startTree(at: root) else { continue }
            while let step = forest.advance(
                untilEndpoint: { _, edge, destination in
                    if let destination { onDestination(edge, destination) }
                    return false
                },
                allowing: { _, _, _ in true }
            ) {
                if case .finished(let vertex) = step { order.append(vertex) }
            }
        }
        return forest.cancellation.hasRunOut ? [] : order
    }
}

extension DepthFirstSearchVisits.Iterator: IteratorProtocol {}

extension DepthFirstSearchVisits: Sequence {
    @inlinable
    public func makeIterator() -> Iterator {
        makeIterator(observation: nil)
    }
}

extension DepthFirstSearchVisits.Visit {
    /// Gets the discovery time of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The discovery time of the vertex.
    @inlinable
    public func discoveryTime(of vertex: Vertex) -> DepthFirstSearchVisits<Graph>.Time {
        switch storage {
            case .visits(let visits): visits.vertices[vertex].map { .discovered($0.discovery) } ?? .undiscovered
            case .properties(let properties): properties[vertex][discoveryTimeProperty]
        }
    }

    /// Gets the finish time of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The finish time of the vertex.
    @inlinable
    public func finishTime(of vertex: Vertex) -> DepthFirstSearchVisits<Graph>.Time {
        switch storage {
            case .visits(let visits): visits.vertices[vertex]?.finish.map { .finished($0) } ?? .undiscovered
            case .properties(let properties): properties[vertex][finishTimeProperty]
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
        graph.predecessorSource(of: predecessorEdge(of: vertex))
    }

    /// Gets the predecessor edge of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The predecessor edge, if one exists.
    @inlinable
    public func predecessorEdge(of vertex: Vertex) -> Edge? {
        switch storage {
            case .visits(let visits): visits.vertices[vertex]?.predecessor
            case .properties(let properties): properties[vertex][predecessorEdgeProperty]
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
        graph.predecessorPath(from: source, to: destination, including: source, same: ==, predecessor: predecessorEdge(of:)) { vertex, _ in vertex }
    }

    /// Gets the edges to a destination.
    ///
    /// - Parameters:
    ///   - destination: The destination vertex.
    ///   - graph: The graph.
    /// - Returns: The edges to the destination, or an empty array if no valid route is available.
    @inlinable
    public func edges(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge] {
        graph.predecessorPath(from: source, to: destination, same: ==, predecessor: predecessorEdge(of:)) { _, edge in edge }
    }

    /// Gets the path to a destination.
    ///
    /// - Parameters:
    ///   - destination: The destination vertex.
    ///   - graph: The graph.
    /// - Returns: The path to the destination, or nil if no valid route is available.
    @inlinable
    public func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        GraphPath { graph.predecessorPath(from: source, to: destination, including: source, same: ==, predecessor: predecessorEdge(of:), transform: $0) }
    }

    /// Gets the current depth.
    ///
    /// - Returns: The current depth.
    @inlinable
    public func depth() -> Int {
        depth(of: currentVertex) ?? 0
    }

    /// Gets the depth of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The depth of the vertex, if it has been visited.
    @inlinable
    public func depth(of vertex: Vertex) -> Int? {
        switch storage {
            case .visits(let visits): visits.vertices[vertex]?.depth
            case .properties(let properties): properties[vertex][depthProperty]
        }
    }
}

extension DepthFirstSearchVisits.Time: Equatable {}

extension DepthFirstSearchVisits.Time: Comparable {
    @inlinable
    public static func < (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case (_, .undiscovered): false
            case (.undiscovered, _): true
            case (.discovered(let lhsValue), .discovered(let rhsValue)): lhsValue < rhsValue
            case (.finished(let lhsValue), .finished(let rhsValue)): lhsValue < rhsValue
            case (.discovered(let lhsValue), .finished(let rhsValue)): lhsValue < rhsValue
            case (.finished(let lhsValue), .discovered(let rhsValue)): lhsValue < rhsValue
        }
    }
}

extension DepthFirstSearchVisits.Time: ExpressibleByIntegerLiteral {
    public typealias IntegerLiteralType = UInt

    @inlinable
    public init(integerLiteral value: UInt) {
        self = .discovered(value)
    }
}

extension DepthFirstSearchVisits.Time: ExpressibleByNilLiteral {
    @inlinable
    public init(nilLiteral: ()) {
        self = .undiscovered
    }
}

extension DepthFirstSearchVisits: AlgorithmObservationSequence {}
