#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import OrderedCollections

    extension GeneralMatchingAlgorithm {
        /// Selects Edmonds' blossom algorithm for maximum-cardinality matching in a general graph.
        public static func blossom<Graph>() -> Self where Self == EdmondsBlossom<Graph> { .init() }
    }

    /// Edmonds' augmenting-path algorithm with contraction of odd cycles.
    ///
    /// Each distinct pair keeps its first encountered edge, in the original direction.
    /// - Complexity: O(V³ + E) time and O(V + E) space with expected constant-time hashing.
    public struct EdmondsBlossom<Graph: VertexListGraph & IncidenceGraph>: GeneralMatchingAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Events emitted during alternating-tree searches.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event {
            /// An even-depth vertex was removed from the queue.
            case vertexExamined(Graph.VertexDescriptor)
            /// An odd cycle was contracted to the named base vertex.
            case blossomContracted(Graph.VertexDescriptor)
            /// An augmenting path increased the number of matched pairs to this count.
            case matchingAugmented(Int)
        }

        /// Creates a maximum-cardinality matching strategy.
        public init() {}

        /// Searches the underlying undirected graph while preserving original edge descriptors.
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            let vertices = OrderedSet(graph.vertices())
            var rows = Array(repeating: OrderedDictionary<Int, Graph.EdgeDescriptor>(), count: vertices.count)
            for (u, vertex) in vertices.enumerated() {
                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let end = graph.destination(of: edge), let v = vertices.firstIndex(of: end),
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
                            forest.parent[v] = u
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

            guard !cancellation.hasRunOut else { return .init(vertices: vertices, pairs: []) }
            var pairs: [(Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.EdgeDescriptor)] = []
            for u in vertices.indices {
                let v = forest.partner[u]
                if u < v, let edge = rows[u][v] { pairs.append((vertices[u], vertices[v], edge)) }
            }
            return .init(vertices: vertices, pairs: pairs)
        }
    }

    extension EdmondsBlossom.Event: VertexExaminedEvent {
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }

    /// Dense indices keep all alternating-tree walks iterative. A missing parent or partner is -1.
    private struct AlternatingForest {
        var partner: [Int]
        var parent: [Int] = []
        var base: [Int] = []
        var outer: [Bool] = []
        private var queue: [Int] = []
        private var head = 0

        init(count: Int) { partner = Array(repeating: -1, count: count) }

        mutating func start(at root: Int) {
            parent = Array(repeating: -1, count: partner.count)
            base = Array(partner.indices)
            outer = Array(repeating: false, count: partner.count)
            queue.removeAll(keepingCapacity: true)
            head = 0
            enqueue(root)
        }

        mutating func enqueue(_ vertex: Int) {
            outer[vertex] = true
            queue.append(vertex)
        }

        mutating func dequeue() -> Int? {
            guard head < queue.count else { return nil }
            defer { head += 1 }
            return queue[head]
        }

        // Two even paths to the same root and the new edge close an odd cycle.
        // Mark the path from one endpoint, then walk the other to their first shared base.
        private func commonBase(_ u: Int, _ v: Int) -> Int {
            var ancestors = Array(repeating: false, count: partner.count)
            var current = base[u]
            while true {
                ancestors[current] = true
                guard partner[current] != -1 else { break }
                current = base[parent[partner[current]]]
            }
            current = base[v]
            while !ancestors[current] { current = base[parent[partner[current]]] }
            return current
        }

        mutating func contract(_ u: Int, _ v: Int) -> Int {
            let root = commonBase(u, v)
            var inside = Array(repeating: false, count: partner.count)
            redirect(from: u, across: v, to: root, inside: &inside)
            redirect(from: v, across: u, to: root, inside: &inside)
            for i in base.indices where inside[base[i]] {
                base[i] = root
                if !outer[i] { enqueue(i) }
            }
            return root
        }

        // Redirect the alternating paths so a later augmentation can enter at any
        // vertex of this blossom and unwind through the original edges.
        private mutating func redirect(from start: Int, across other: Int, to root: Int, inside: inout [Bool]) {
            var vertex = start
            var previous = other
            while base[vertex] != root {
                let mate = partner[vertex]
                inside[base[vertex]] = true
                inside[base[mate]] = true
                parent[vertex] = previous
                previous = mate
                vertex = parent[mate]
            }
        }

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
