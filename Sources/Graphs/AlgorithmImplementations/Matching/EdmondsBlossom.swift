#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import OrderedCollections

    extension GeneralMatchingAlgorithm {
        /// Selects Edmonds' blossom algorithm for maximum-cardinality matching in a general graph.
        @inlinable
        public static func blossom<Graph>() -> Self where Self == EdmondsBlossom<Graph> { .init() }
    }

    /// Edmonds' augmenting-path algorithm with contraction of odd cycles.
    ///
    /// Each distinct pair keeps its first encountered edge, in the original direction.
    /// - Complexity: O(V³ + E) time and O(V + E) space with expected constant-time hashing.
    public struct EdmondsBlossom<Graph: VertexListGraph & IncidenceGraph>: GeneralMatchingAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        /// Events emitted during alternating-tree searches.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// An even-depth vertex was removed from the queue.
            case vertexExamined(Graph.VertexDescriptor)
            /// An odd cycle was contracted to the named base vertex.
            case blossomContracted(Graph.VertexDescriptor)
            /// An augmenting path increased the number of matched pairs to this count.
            case matchingAugmented(Int)
        }

        /// Creates a maximum-cardinality matching strategy.
        @inlinable
        public init() {}

        /// Searches the underlying undirected graph while preserving original edge descriptors.
        @inlinable
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            let vertices: UniqueElements<Graph.VertexDescriptor>
            if cancellation.enabled {
                // Growing the index can rehash a whole prefix after a descriptor cancels the task.
                let listing = cancellation.collected(graph.vertices())
                var index = OrderedSet<Graph.VertexDescriptor>(minimumCapacity: listing.count)
                for vertex in listing {
                    guard !cancellation.hasRunOut else { return .init(vertices: [], pairs: []) }
                    index.append(vertex)
                }
                vertices = UniqueElements(index)
            } else {
                vertices = UniqueElements(graph.vertices())
            }
            var rows = Array(repeating: OrderedDictionary<Int, Graph.EdgeDescriptor>(), count: vertices.count)
            for (u, vertex) in vertices.enumerated() {
                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let end = graph.destination(of: edge), !cancellation.hasRunOut, let v = vertices.firstIndex(of: end),
                        v != u, rows[u][v] == nil
                    else { continue }
                    rows[u][v] = edge
                    rows[v][u] = edge
                }
            }

            var forest = AlternatingForest(count: vertices.count)
            var size = 0
            for root in vertices.indices where forest.partner[root] == -1 {
                if cancellation.hasRunOut { break }
                forest.start(at: root)
                search: while let u = forest.dequeue() {
                    if cancellation.hasRunOut { break }
                    observation?.receive(.vertexExamined(vertices[u]))
                    for v in rows[u].keys {
                        if cancellation.hasRunOut { break search }
                        if forest.base[u] == forest.base[v] || forest.partner[u] == v { continue }
                        if forest.outer[v] {
                            let base = forest.contract(u, v)
                            observation?.receive(.blossomContracted(vertices[base]))
                        } else if forest.parent[v] == -1 {
                            forest.reach(v, from: u)
                            let next = forest.partner[v]
                            if next == -1 {
                                forest.augment(endingAt: v)
                                size += 1
                                observation?.receive(.matchingAugmented(size))
                                break search
                            }
                            forest.enqueue(next)
                        }
                    }
                }
            }

            guard !cancellation.hasRunOut else { return .init(vertices: [], pairs: []) }
            return result(vertices: vertices, rows: rows, partners: forest.partner, size: size, cancellation: cancellation)
        }

        // The forest already identifies unmatched vertices. Record them directly instead
        // of hashing every vertex into a set and then removing each matched pair.
        @inlinable
        func result(
            vertices: UniqueElements<Graph.VertexDescriptor>,
            rows: [OrderedDictionary<Int, Graph.EdgeDescriptor>],
            partners: [Int],
            size: Int,
            cancellation: GraphCancellation
        ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
            var unmatched = Set<Graph.VertexDescriptor>(minimumCapacity: vertices.count - 2 * size)
            var positions = [Graph.VertexDescriptor: Int](minimumCapacity: 2 * size)
            var links: [SimpleEdge<Graph.VertexDescriptor>] = []
            var edges: [Graph.EdgeDescriptor] = []
            links.reserveCapacity(size)
            edges.reserveCapacity(size)
            for u in vertices.indices {
                guard !cancellation.hasRunOut else { return .init(vertices: [], pairs: []) }
                let v = partners[u]
                if v == -1 {
                    unmatched.insert(vertices[u])
                } else if u < v, let edge = rows[u][v] {
                    positions[vertices[u]] = edges.count
                    guard !cancellation.hasRunOut else { return .init(vertices: [], pairs: []) }
                    positions[vertices[v]] = edges.count
                    links.append(SimpleEdge(source: vertices[u], destination: vertices[v]))
                    edges.append(edge)
                }
            }
            guard !cancellation.hasRunOut else { return .init(vertices: [], pairs: []) }
            return .init(matchingEdges: edges, unmatchedVertices: unmatched, positions: positions, links: links)
        }
    }

    extension EdmondsBlossom.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }

    /// Dense indices keep all alternating-tree walks iterative. A missing parent or partner is -1.
    ///
    /// A search only resets the vertices that the previous one reached, and a contraction only visits
    /// the vertices of the cycle. The work follows the size of the tree instead of the whole graph.
    @usableFromInline
    struct AlternatingForest {
        @usableFromInline private(set) var partner: [Int]
        @usableFromInline private(set) var parent: [Int]
        @usableFromInline private(set) var base: [Int]
        @usableFromInline private(set) var outer: [Bool]
        private var queue: [Int] = []
        private var head = 0
        private var reached: [Int] = []

        // Vertices with the same base form a list that starts at the base.
        private var nextMember: [Int]
        private var lastMember: [Int]

        // A vertex is marked if it holds the latest stamp, so a new stamp clears every mark.
        private var marks: [Int]
        private var stamp = 0

        @usableFromInline
        init(count: Int) {
            partner = Array(repeating: -1, count: count)
            parent = partner
            base = Array(0 ..< count)
            outer = Array(repeating: false, count: count)
            nextMember = partner
            lastMember = base
            marks = Array(repeating: 0, count: count)
        }

        @usableFromInline
        mutating func start(at root: Int) {
            for vertex in reached {
                parent[vertex] = -1
                base[vertex] = vertex
                outer[vertex] = false
                nextMember[vertex] = -1
                lastMember[vertex] = vertex
            }
            reached.removeAll(keepingCapacity: true)
            queue.removeAll(keepingCapacity: true)
            head = 0
            reached.append(root)
            enqueue(root)
        }

        /// Adds a vertex below `parent`. Its partner, if it has one, joins the tree with it.
        @usableFromInline
        mutating func reach(_ vertex: Int, from parent: Int) {
            self.parent[vertex] = parent
            reached.append(vertex)
            if partner[vertex] != -1 { reached.append(partner[vertex]) }
        }

        @usableFromInline
        mutating func enqueue(_ vertex: Int) {
            outer[vertex] = true
            queue.append(vertex)
        }

        @usableFromInline
        mutating func dequeue() -> Int? {
            guard head < queue.count else { return nil }
            defer { head += 1 }
            return queue[head]
        }

        // Two even paths to the same root and the new edge close an odd cycle.
        // Mark the path from one endpoint, then walk the other to their first shared base.
        private mutating func commonBase(_ u: Int, _ v: Int) -> Int {
            stamp += 1
            var current = base[u]
            while true {
                marks[current] = stamp
                guard partner[current] != -1 else { break }
                current = base[parent[partner[current]]]
            }
            current = base[v]
            while marks[current] != stamp { current = base[parent[partner[current]]] }
            return current
        }

        @usableFromInline
        mutating func contract(_ u: Int, _ v: Int) -> Int {
            let root = commonBase(u, v)
            stamp += 1
            marks[root] = stamp
            var absorbed: [Int] = []
            redirect(from: u, across: v, to: root, absorbing: &absorbed)
            redirect(from: v, across: u, to: root, absorbing: &absorbed)

            var turnedOuter: [Int] = []
            for old in absorbed {
                nextMember[lastMember[root]] = old
                lastMember[root] = lastMember[old]
                var member = old
                while member != -1 {
                    base[member] = root
                    if !outer[member] { turnedOuter.append(member) }
                    member = nextMember[member]
                }
            }
            // Vertices join the queue in graph order, whichever way the cycle was walked.
            turnedOuter.sort()
            for vertex in turnedOuter { enqueue(vertex) }
            return root
        }

        // Redirect the alternating paths so a later augmentation can enter at any
        // vertex of this blossom and unwind through the original edges.
        private mutating func redirect(from start: Int, across other: Int, to root: Int, absorbing absorbed: inout [Int]) {
            var vertex = start
            var previous = other
            while base[vertex] != root {
                let mate = partner[vertex]
                absorb(base[vertex], into: &absorbed)
                absorb(base[mate], into: &absorbed)
                parent[vertex] = previous
                previous = mate
                vertex = parent[mate]
            }
        }

        private mutating func absorb(_ base: Int, into absorbed: inout [Int]) {
            guard marks[base] != stamp else { return }
            marks[base] = stamp
            absorbed.append(base)
        }

        @usableFromInline
        mutating func augment(endingAt end: Int) {
            var vertex = end
            while vertex != -1 {
                let previous = parent[vertex]
                let next = partner[previous]
                partner[previous] = vertex
                partner[vertex] = previous
                vertex = next
            }
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsBlossom {
    /// Typed selectors for Edmonds’ blossom algorithm.
    public enum EventCases {
        /// Selects even-depth vertices removed from the queue.
        public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> { .vertexExamined }

        /// Selects the base vertex of each contracted odd cycle.
        public static var blossomContracted: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .init {
                guard case .blossomContracted(let base) = $0 else { return nil }
                return base
            }
        }

        /// Selects the number of matched pairs after each augmentation.
        public static var matchingAugmented: AlgorithmEventCase<Event, Int> {
            .init {
                guard case .matchingAugmented(let size) = $0 else { return nil }
                return size
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsBlossom.Event: Sendable where Graph.VertexDescriptor: Sendable {}
