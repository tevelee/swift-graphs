#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Hopcroft-Karp algorithm for finding maximum matching in bipartite graphs.
    ///
    /// This algorithm finds the maximum matching by repeatedly finding augmenting paths
    /// and increasing the matching size. It uses BFS to find multiple disjoint augmenting
    /// paths in each iteration, making it more efficient than the basic augmenting path approach.
    ///
    /// - Complexity: O(E * sqrt(V)) where E is the number of edges and V is the number of vertices
    public struct HopcroftKarp<Graph: BipartiteGraph & IncidenceGraph>: Sendable where Graph.VertexDescriptor: Hashable {
        /// An event emitted synchronously while Hopcroft-Karp advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex was examined during an augmenting-path search.
            case vertexExamined(Vertex)
            /// An edge was examined during an augmenting-path search.
            case edgeExamined(Edge)
            /// An augmenting path was found.
            case augmentingPathFound([Edge])
            /// Matching augmentation along a path started.
            case matchingAugmentationStarted([Edge])
            /// The matching was updated with an edge's endpoints.
            case matchingUpdated(MatchingUpdate)
            /// A search iteration started.
            case iterationStarted(Int)
        }

        /// Creates a new Hopcroft-Karp algorithm.
        @inlinable
        public init() {}

        /// Finds the maximum matching using Hopcroft-Karp algorithm.
        ///
        /// - Parameters:
        ///   - graph: The bipartite graph to find matching in
        ///   - observation: An optional algorithm observation
        /// - Returns: The maximum matching result
        @inlinable
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MatchingResult<Vertex, Edge> {
            var partners = SparsePropertyMap<Vertex, Vertex>()
            let partitions = MatchingPartitions(graph)
            let result = solve(in: graph, partitions: partitions, partners: &partners, observation: observation)
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .empty }
            var pairs: [(left: Vertex, right: Vertex, edge: Edge)] = []
            pairs.reserveCapacity(result.size)
            for i in result.edges.indices {
                guard !cancellation.hasRunOut else { return .empty }
                guard let edge = result.edges[i] else { continue }
                let left = partitions.left[i]
                if let right = partners[left] { pairs.append((left, right, edge)) }
            }
            return MatchingResult(pairs: pairs, partitions: partitions)
        }

        /// Finds the maximum matching using the supplied map for partner lookups.
        @inlinable
        public func maximumMatching(
            in graph: Graph,
            storingPartnersIn partners: inout some MutablePropertyMap<Vertex, Vertex?>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Int {
            solve(in: graph, partitions: MatchingPartitions(graph), partners: &partners, observation: observation).size
        }

        @inlinable
        func solve(
            in graph: Graph,
            partitions: MatchingPartitions<Vertex>,
            partners: inout some MutablePropertyMap<Vertex, Vertex?>,
            observation: AlgorithmObservation<Event>?
        ) -> (size: Int, edges: [Edge?]) {
            var search = Search(graph: graph, partitions: partitions, partners: &partners)
            var size = 0
            var iteration = 0
            while !search.cancellation.hasRunOut {
                iteration += 1
                observation?.receive(.iterationStarted(iteration))
                guard !search.cancellation.hasRunOut, size < search.left.count else { break }
                if iteration == 1 {
                    guard search.firstLayer(observation: observation) else { break }
                } else if !search.buildLayers(partners: partners, observation: observation) {
                    break
                }
                for root in search.left.indices {
                    guard !search.cancellation.hasRunOut else { break }
                    guard search.depth[root] == 0 else { continue }
                    if search.augment(from: root, partners: &partners, observation: observation) { size += 1 }
                }
            }
            return (search.cancellation.hasRunOut ? 0 : size, search.matchedEdges)
        }

        @usableFromInline
        struct Search {
            @usableFromInline
            struct Candidate {
                @usableFromInline let edge: Edge
                @usableFromInline let right: Vertex
                @usableFromInline let reversed: Bool

                @inlinable
                init(edge: Edge, right: Vertex, reversed: Bool) {
                    self.edge = edge
                    self.right = right
                    self.reversed = reversed
                }

                @inlinable
                func update(with left: Vertex) -> MatchingUpdate {
                    reversed ? MatchingUpdate(source: right, destination: left) : MatchingUpdate(source: left, destination: right)
                }
            }

            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let left: [Vertex]
            @usableFromInline let index: [Vertex: Int]
            @usableFromInline let candidates: [[Candidate]]
            @usableFromInline var matchedEdges: [Edge?]
            @usableFromInline var depth: [Int]
            @usableFromInline var cursor: [Int]
            @usableFromInline var shortest = Int.max
            @usableFromInline var path: [Int] = []

            @inlinable
            init(graph: Graph, partitions: MatchingPartitions<Vertex>, partners: inout some MutablePropertyMap<Vertex, Vertex?>) {
                let left = partitions.left
                self.left = left
                index = partitions.leftIndex
                var hasCandidates = false
                var candidates = Array(repeating: [Candidate](), count: left.count)
                graph.forEachMatchingCandidate(
                    in: partitions,
                    visit: { partners[$0] = nil },
                    candidate: { i, right, edge, reversed in
                        hasCandidates = true
                        candidates[i].append(Candidate(edge: edge, right: right, reversed: reversed))
                    }
                )
                if hasCandidates { shortest = 1 }
                self.candidates = candidates
                matchedEdges = Array(repeating: nil, count: left.count)
                depth = []
                cursor = []
            }

            // Initially every vertex is free. Any candidate gives a shortest path of
            // length one, so only observers need a complete scan of the first layer.
            @inlinable
            mutating func firstLayer(observation: AlgorithmObservation<Event>?) -> Bool {
                if let observation {
                    for i in left.indices {
                        guard !cancellation.hasRunOut else { return false }
                        observation.receive(.vertexExamined(left[i]))
                        for candidate in candidates[i] {
                            guard !cancellation.hasRunOut else { return false }
                            observation.receive(.edgeExamined(candidate.edge))
                        }
                    }
                }
                guard !cancellation.hasRunOut, shortest == 1 else { return false }
                depth = Array(repeating: 0, count: left.count)
                cursor = Array(repeating: 0, count: left.count)
                return true
            }

            @inlinable
            mutating func buildLayers(partners: some PropertyMap<Vertex, Vertex?>, observation: AlgorithmObservation<Event>?) -> Bool {
                depth = Array(repeating: .max, count: left.count)
                cursor = Array(repeating: 0, count: left.count)
                shortest = .max
                var queue: [Int] = []
                for i in left.indices {
                    guard !cancellation.hasRunOut else { return false }
                    guard matchedEdges[i] == nil else { continue }
                    depth[i] = 0
                    queue.append(i)
                }
                var head = 0
                while head < queue.count {
                    guard !cancellation.hasRunOut else { return false }
                    let i = queue[head]
                    head += 1
                    if depth[i] >= shortest { break }
                    observation?.receive(.vertexExamined(left[i]))
                    for candidate in candidates[i] {
                        guard !cancellation.hasRunOut else { return false }
                        if let observation {
                            observation.receive(.edgeExamined(candidate.edge))
                            guard !cancellation.hasRunOut else { return false }
                        }
                        if let partner = partners[candidate.right] {
                            guard !cancellation.hasRunOut, let next = index[partner] else { continue }
                            if depth[next] == .max {
                                depth[next] = depth[i] + 1
                                queue.append(next)
                            }
                        } else {
                            shortest = depth[i] + 1
                        }
                    }
                }
                return shortest != .max
            }

            @inlinable
            mutating func augment(
                from root: Int,
                partners: inout some MutablePropertyMap<Vertex, Vertex?>,
                observation: AlgorithmObservation<Event>?
            ) -> Bool {
                path.removeAll(keepingCapacity: true)
                path.append(root)
                while let i = path.last {
                    guard !cancellation.hasRunOut else { return false }
                    guard cursor[i] < candidates[i].count else {
                        depth[i] = .max
                        path.removeLast()
                        continue
                    }
                    let candidate = candidates[i][cursor[i]]
                    cursor[i] += 1
                    if let partner = partners[candidate.right] {
                        // Following a matched right vertex would require another layer.
                        guard depth[i] + 1 < shortest, !cancellation.hasRunOut, let next = index[partner] else { continue }
                        if depth[next] == depth[i] + 1 { path.append(next) }
                    } else if depth[i] + 1 == shortest {
                        return applyPath(partners: &partners, observation: observation)
                    }
                }
                return false
            }

            @inlinable
            mutating func applyPath(
                partners: inout some MutablePropertyMap<Vertex, Vertex?>,
                observation: AlgorithmObservation<Event>?
            ) -> Bool {
                if let observation {
                    var edges: [Edge] = []
                    for step in path {
                        guard !cancellation.hasRunOut else { return false }
                        if let old = matchedEdges[step] { edges.append(old) }
                        edges.append(candidates[step][cursor[step] - 1].edge)
                    }
                    observation.receive(.augmentingPathFound(edges))
                    guard !cancellation.hasRunOut else { return false }
                    observation.receive(.matchingAugmentationStarted(edges))
                }
                for step in path {
                    guard !cancellation.hasRunOut else { return false }
                    let selected = candidates[step][cursor[step] - 1]
                    partners[left[step]] = selected.right
                    guard !cancellation.hasRunOut else { return false }
                    partners[selected.right] = left[step]
                    guard !cancellation.hasRunOut else { return false }
                    matchedEdges[step] = selected.edge
                    depth[step] = .max
                    observation?.receive(.matchingUpdated(selected.update(with: left[step])))
                }
                return true
            }
        }
    }

    extension HopcroftKarp: MatchingAlgorithm {
        public typealias Graph = Graph
    }

    extension MatchingAlgorithm {
        /// Creates a Hopcroft-Karp algorithm.
        ///
        /// - Returns: A Hopcroft-Karp algorithm instance.
        @inlinable
        public static func hopcroftKarp<Graph>() -> Self where Self == HopcroftKarp<Graph> {
            .init()
        }
    }

    extension HopcroftKarp.Event: VertexExaminedEvent, EdgeExaminedEvent {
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

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension HopcroftKarp {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// Details about adding an edge's endpoints to the matching.
    public struct MatchingUpdate {
        /// The edge's source endpoint.
        public let source: Vertex
        /// The edge's destination endpoint.
        public let destination: Vertex

        /// Creates matching-update details.
        @inlinable
        init(source: Vertex, destination: Vertex) {
            self.source = source
            self.destination = destination
        }
    }

    /// Typed selectors for Hopcroft-Karp events.
    public enum EventCases {
        /// Selects examined vertices.
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
            .vertexExamined
        }
        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
        }
        /// Selects found augmenting paths.
        public static var augmentingPathFound: AlgorithmEventCase<Event, [Edge]> {
            .init {
                guard case .augmentingPathFound(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects matching augmentations as they start.
        public static var matchingAugmentationStarted: AlgorithmEventCase<Event, [Edge]> {
            .init {
                guard case .matchingAugmentationStarted(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects matching updates.
        public static var matchingUpdated: AlgorithmEventCase<Event, MatchingUpdate> {
            .init {
                guard case .matchingUpdated(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects search iteration starts.
        public static var iterationStarted: AlgorithmEventCase<Event, Int> {
            .init {
                guard case .iterationStarted(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension HopcroftKarp.MatchingUpdate: Sendable where Graph.VertexDescriptor: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension HopcroftKarp.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}
