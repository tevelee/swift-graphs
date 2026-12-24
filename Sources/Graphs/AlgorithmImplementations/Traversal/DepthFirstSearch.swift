import HashTreeCollections
import OrderedCollections

/// Depth-First Search algorithm for traversing graphs.
///
/// Depth-First Search explores vertices by going as deep as possible along each branch
/// before backtracking. It can be used to detect cycles, find connected components,
/// and perform topological sorting.
///
/// - Complexity: O(V + E) by default. A bounded search that reopens vertices
///   can examine their outgoing edges again at each shallower depth.
public struct DepthFirstSearch<Graph: IncidenceGraph> where Graph.VertexDescriptor: Hashable {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// The discovery and finish time of a vertex in DFS.
    public enum Time: Sendable {
        /// The vertex has not been discovered yet.
        case undiscovered
        /// The vertex was discovered at the given time.
        case discovered(UInt)
        /// The vertex was finished at the given time.
        case finished(UInt)
    }

    /// An event emitted synchronously while depth-first search advances.
    public enum Event {
        case vertexDiscovered(Vertex)
        case vertexExamined(Vertex)
        /// An outgoing incidence examined in adjacency order when its vertex is expanded.
        case edgeExamined(Edge)
        /// The accepted edge that discovers a child in this DFS tree.
        case treeEdgeTraversed(Edge)
        /// An edge to a vertex on the active DFS stack, including a self-loop.
        case backEdgeTraversed(Edge)
        /// A non-tree edge to a finished descendant of the current vertex.
        case forwardEdgeTraversed(Edge)
        /// An edge to a finished vertex outside the current vertex’s descendants.
        case crossEdgeTraversed(Edge)
        case vertexFinished(Vertex)
    }

    /// A candidate tree edge presented to a traversal policy.
    public struct TraversalCandidate {
        public let from: Vertex
        public let to: Vertex
        public let via: Edge
        public let context: Result

        @inlinable
        public init(from: Vertex, to: Vertex, via: Edge, context: Result) {
            self.from = from
            self.to = to
            self.via = via
            self.context = context
        }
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
            @usableFromInline let depth: UInt
            @usableFromInline let predecessor: Edge?

            @inlinable init(discovery: UInt, depth: UInt, predecessor: Edge?) {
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
    public struct Result {
        public typealias Vertex = Graph.VertexDescriptor
        public typealias Edge = Graph.EdgeDescriptor
        /// Starting vertex of this route.
        public let source: Vertex
        public let currentVertex: Vertex
        /// Property key for the discovery time.
        public let discoveryTimeProperty: any VertexProperty<Time>.Type
        /// Property key for the finish time.
        public let finishTimeProperty: any VertexProperty<Time>.Type
        /// Property key for the incoming tree edge.
        public let predecessorEdgeProperty: any VertexProperty<Edge?>.Type
        /// Property key for the tree depth.
        public let depthProperty: any VertexProperty<UInt?>.Type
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
        public init(
            source: Vertex,
            currentVertex: Vertex,
            discoveryTimeProperty: any VertexProperty<Time>.Type,
            finishTimeProperty: any VertexProperty<Time>.Type,
            predecessorEdgeProperty: any VertexProperty<Edge?>.Type,
            depthProperty: any VertexProperty<UInt?>.Type,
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
        @usableFromInline static var defaultValue: UInt? { nil }
    }

    /// A frame in the DFS stack.
    public struct DFSFrame {
        /// The vertex in this frame.
        @usableFromInline
        let vertex: Vertex
        /// Whether this is the first visit to the vertex.
        @usableFromInline
        var isFirstVisit: Bool
        /// The depth of the vertex in the DFS tree.
        @usableFromInline
        let depth: UInt

        @usableFromInline
        var discoveryTime: UInt = 0
        @usableFromInline
        var edges: Graph.OutgoingEdges.Iterator?
        @usableFromInline
        var examinedEdges: IndexingIterator<[Edge]>?

        @inlinable
        public init(vertex: Vertex, isFirstVisit: Bool, depth: UInt) {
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
    @usableFromInline var strategy: DFSSearch<Graph>

    /// Creates a depth-first search starting at the source.
    @inlinable
    public init(on graph: Graph, from source: Vertex) {
        self.init(on: graph, from: source, observation: nil, strategy: .dfs())
    }

    @inlinable
    init(on graph: Graph, from source: Vertex, observation: AlgorithmObservation<Event>?, strategy: DFSSearch<Graph>) {
        self.graph = graph
        self.source = source
        self.observation = observation
        self.strategy = strategy
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (TraversalCandidate) -> Bool) -> Self {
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
        if let limit = strategy.reopeningDepth { iterator.forest.depthBound = .init(limit) }
        return iterator
    }

    /// One pass over a sequence of roots. A parent resumes its outgoing edges
    /// after a child finishes, so only ancestors are active at edge classification.
    @usableFromInline
    struct Forest {
        @usableFromInline
        enum Visit {
            case active
            case finished(discoveryTime: UInt)
        }

        @usableFromInline
        enum Step {
            case discovered(Vertex, via: Edge?, depth: UInt)
            case finished(Vertex)
        }

        /// Only candidates shallower than a depth already reached can reopen a vertex.
        @usableFromInline
        struct DepthBound {
            @usableFromInline var limit: UInt
            @usableFromInline var depths = SparsePropertyMap<Vertex, UInt>()
            @usableFromInline var encounteredCutoff = false
            @usableFromInline var deepestRecorded: UInt = 0

            @inlinable
            init(_ limit: UInt, rows: SearchRows<Graph>? = .forReopening()) {
                self.limit = limit
                self.rows = rows
            }

            // Only a bounded pass over potentially single-pass input needs replay cursors.
            @usableFromInline let rows: SearchRows<Graph>?
            @usableFromInline var cursors: [SearchRows<Graph>.Edges] = []
        }

        @usableFromInline let cancellation = GraphCancellation(Graph.self)
        @usableFromInline var nextInorderEdge: ((inout DFSFrame, Bool) -> Edge?)?
        @usableFromInline var depthBound: DepthBound?
        @usableFromInline let graph: Graph
        @usableFromInline let observation: AlgorithmObservation<Event>?
        @usableFromInline var visits = SparsePropertyMap<Vertex, Visit>()
        @usableFromInline var stack: [DFSFrame] = []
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
            let depth = UInt(stack.count)
            var frame = DFSFrame(vertex: vertex, isFirstVisit: true, depth: depth)
            frame.discoveryTime = time
            stack.append(frame)
            // Vertex hashing and equality can run caller code during a map access.
            visits[vertex] = .active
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
            if let rows = depthBound?.rows {
                if stack[index].isFirstVisit {
                    stack[index].isFirstVisit = false
                    let outgoing = rows.edges(of: stack[index].vertex, in: graph, cancellation: cancellation)
                    // Examine a copy of the cursor before classification. Without
                    // an observer, pull just enough to find the next child.
                    if let observation {
                        for edge in outgoing { observation.receive(.edgeExamined(edge)) }
                    }
                    depthBound?.cursors.append(outgoing)
                }
                if let edge = depthBound?.cursors[index].next() { return edge }
                depthBound?.cursors.removeLast()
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
            onBackEdge: (Vertex, [DFSFrame]) -> Void = { _, _ in },
            // A cross edge leads to a completed subtree. Pass the target discovery time.
            onCrossEdge: (UInt) -> Void = { _ in },
            onIncidence: (Vertex, Edge) -> Void = { _, _ in },
            until stop: (Edge) -> Bool = { _ in false },
            // Some consumers must reject a missing endpoint and retain every
            // resolved incidence, including edges to previously visited vertices.
            untilEndpoint: (Vertex, Edge, Vertex?) -> Bool = { _, _, _ in false },
            untilBackEdge: (Vertex, Edge) -> Bool = { _, _ in false },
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
                        if let limit = depthBound?.limit, UInt(stack.count) > limit {
                            depthBound?.encounteredCutoff = true
                            continue
                        }
                        guard allowing(vertex, destination, edge), !cancellation.hasRunOut else { continue }
                        observation?.receive(.treeEdgeTraversed(edge))
                        return discover(destination, via: edge)
                    case .active:
                        if untilBackEdge(destination, edge) { return nil }
                        onBackEdge(destination, stack)
                        guard !cancellation.hasRunOut else { return nil }
                        observation?.receive(.backEdgeTraversed(edge))
                    case .finished(let discoveryTime):
                        let previousDepth = UInt(stack.count) < (depthBound?.deepestRecorded ?? 0) ? depthBound?.depths[destination] : nil
                        guard !cancellation.hasRunOut else { return nil }
                        if let previousDepth, UInt(stack.count) < previousDepth {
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
        @usableFromInline let shouldTraverse: ((TraversalCandidate) -> Bool)?
        @usableFromInline var forest: Forest
        @usableFromInline var visits = Visits()

        @usableFromInline var recordsResults = true

        /// Creates an iterator that starts its first visit when advanced.
        @inlinable
        public init(
            graph: Graph,
            source: Vertex,
            observation: AlgorithmObservation<Event>? = nil,
            shouldTraverse: ((TraversalCandidate) -> Bool)? = nil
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
            shouldTraverse: ((TraversalCandidate) -> Bool)?,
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
                    let context = Result(source: source, currentVertex: from, visits: map)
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
        public mutating func next() -> Result? {
            guard !finished else { return nil }
            while let step = advance() {
                if case .finished(let vertex) = step {
                    return Result(source: source, currentVertex: vertex, visits: visits)
                }
            }
            finished = true
            return nil
        }
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Visits every tree once without building search snapshots. A back edge closes
    /// the suffix of the active path beginning at its destination.
    @inlinable
    func depthFirstFinishOrder(
        observation: AlgorithmObservation<DepthFirstSearch<Self>.Event>?,
        onBackEdge: (VertexDescriptor, [DepthFirstSearch<Self>.DFSFrame]) -> Void = { _, _ in }
    ) -> [VertexDescriptor] {
        var forest = DepthFirstSearch<Self>.Forest(graph: self, observation: observation)
        guard !forest.cancellation.hasRunOut else { return [] }
        let roots = vertices()
        var order: [VertexDescriptor] = []
        let count = roots.underestimatedCount
        forest.reserveVisitCapacity(count)
        order.reserveCapacity(count)
        for root in roots {
            guard !forest.cancellation.hasRunOut else { return [] }
            guard forest.startTree(at: root) else { continue }
            while let step = forest.advance(onBackEdge: onBackEdge, allowing: { _, _, _ in true }) {
                if case .finished(let vertex) = step { order.append(vertex) }
            }
        }
        return forest.cancellation.hasRunOut ? [] : order
    }
}

extension DepthFirstSearch.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension DepthFirstSearch.Event: VertexDiscoveredEvent, VertexExaminedEvent, EdgeExaminedEvent {
    @inlinable
    public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexDiscovered(let vertex) = event else { return nil }
        return vertex
    }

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

extension DepthFirstSearch.Iterator: IteratorProtocol {}

extension DepthFirstSearch: Sequence {
    @inlinable
    public func makeIterator() -> Iterator {
        makeIterator(observation: nil)
    }
}

extension DepthFirstSearch.Result {
    /// Gets the discovery time of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The discovery time of the vertex.
    @inlinable
    public func discoveryTime(of vertex: Vertex) -> DepthFirstSearch<Graph>.Time {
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
    public func finishTime(of vertex: Vertex) -> DepthFirstSearch<Graph>.Time {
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
        predecessorEdge(of: vertex).flatMap(graph.source)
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
    /// - Returns: The path to the destination, or an empty array if no valid route is available.
    @inlinable
    public func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [(vertex: Vertex, edge: Edge)] {
        graph.predecessorPath(from: source, to: destination, same: ==, predecessor: predecessorEdge(of:)) { ($0, $1) }
    }

    /// Gets the current depth.
    ///
    /// - Returns: The current depth.
    @inlinable
    public func depth() -> UInt {
        depth(of: currentVertex) ?? 0
    }

    /// Gets the depth of a vertex.
    ///
    /// - Parameter vertex: The vertex.
    /// - Returns: The depth of the vertex, if it has been visited.
    @inlinable
    public func depth(of vertex: Vertex) -> UInt? {
        switch storage {
            case .visits(let visits): visits.vertices[vertex]?.depth
            case .properties(let properties): properties[vertex][depthProperty]
        }
    }
}

extension DepthFirstSearch.Time: Equatable {}

extension DepthFirstSearch.Time: Comparable {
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

extension DepthFirstSearch.Time: ExpressibleByIntegerLiteral {
    public typealias IntegerLiteralType = UInt

    @inlinable
    public init(integerLiteral value: UInt) {
        self = .discovered(value)
    }
}

extension DepthFirstSearch.Time: ExpressibleByNilLiteral {
    @inlinable
    public init(nilLiteral: ()) {
        self = .undiscovered
    }
}

extension DepthFirstSearch: AlgorithmObservationSequence {}

extension DepthFirstSearch {
    /// Named selectors for depth-first-search events.
    public enum EventCases {
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexDiscovered(let value) = $0 { value } else { nil } } }
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexExamined(let value) = $0 { value } else { nil } } }
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> { .init { if case .edgeExamined(let value) = $0 { value } else { nil } } }
        public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .treeEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var backEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .backEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var forwardEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .forwardEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        public static var crossEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .crossEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexFinished(let value) = $0 { value } else { nil } } }
    }
}
