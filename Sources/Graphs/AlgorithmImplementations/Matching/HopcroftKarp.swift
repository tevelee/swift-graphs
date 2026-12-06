#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Hopcroft-Karp algorithm for finding maximum matching in bipartite graphs.
    ///
    /// This algorithm finds the maximum matching by repeatedly finding augmenting paths
    /// and increasing the matching size. It uses BFS to find multiple disjoint augmenting
    /// paths in each iteration, making it more efficient than the basic augmenting path approach.
    ///
    /// - Complexity: O(E * sqrt(V)) where E is the number of edges and V is the number of vertices
    public struct HopcroftKarp<Graph: BipartiteGraph & IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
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
            public init(source: Vertex, destination: Vertex) {
                self.source = source
                self.destination = destination
            }
        }

        /// An event emitted synchronously while Hopcroft-Karp advances.
        public enum Event {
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

        /// Typed selectors for Hopcroft-Karp events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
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
            let (size, edges) = solve(in: graph, partners: &partners, observation: observation)
            let matched = Set(partners.values.keys)
            let left = Set(graph.leftPartition())
            let right = Set(graph.rightPartition())
            return MatchingResult(
                matchingSize: size,
                matchingEdges: edges.compactMap { $0 },
                matchedVertices: matched,
                unmatchedVertices: left.union(right).subtracting(matched),
                matchedLeftVertices: left.intersection(matched),
                matchedRightVertices: right.intersection(matched),
                unmatchedLeftVertices: left.subtracting(matched),
                unmatchedRightVertices: right.subtracting(matched),
                partnerMap: partners.values
            )
        }

        /// Finds the maximum matching using the supplied map for partner lookups.
        @inlinable
        public func maximumMatching(
            in graph: Graph,
            storingPartnersIn partners: inout some MutablePropertyMap<Vertex, Vertex?>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Int {
            solve(in: graph, partners: &partners, observation: observation).size
        }

        @usableFromInline
        func solve(
            in graph: Graph,
            partners: inout some MutablePropertyMap<Vertex, Vertex?>,
            observation: AlgorithmObservation<Event>?
        ) -> (size: Int, edges: [Edge?]) {
            for vertex in graph.vertices() { partners[vertex] = nil }
            var search = Search(graph: graph)
            var size = 0
            var iteration = 0
            while true {
                iteration += 1
                observation?.receive(.iterationStarted(iteration))
                guard search.buildLayers(partners: partners, observation: observation) else { break }
                for root in search.left.indices where search.depth[root] == 0 {
                    if search.augment(from: root, partners: &partners, observation: observation) { size += 1 }
                }
            }
            return (size, search.matchedEdges)
        }

        private struct Search {
            struct Candidate {
                let edge: Edge
                let right: Vertex
                let reversed: Bool

                func update(with left: Vertex) -> MatchingUpdate {
                    reversed ? MatchingUpdate(source: right, destination: left) : MatchingUpdate(source: left, destination: right)
                }
            }

            let left: [Vertex]
            let index: [Vertex: Int]
            let candidates: [[Candidate]]
            var matchedEdges: [Edge?]
            var depth: [Int]
            var cursor: [Int]
            var shortest = Int.max

            init(graph: Graph) {
                let left = Array(graph.leftPartition())
                self.left = left
                let index = Dictionary(uniqueKeysWithValues: left.enumerated().map { ($1, $0) })
                self.index = index
                var candidates = Array(repeating: [Candidate](), count: left.count)
                // Orient eligibility left-to-right while retaining each original edge descriptor.
                for vertex in graph.vertices() {
                    for edge in graph.outgoingEdges(of: vertex) {
                        guard let other = graph.destination(of: edge) else { continue }
                        if let i = index[vertex] {
                            candidates[i].append(Candidate(edge: edge, right: other, reversed: false))
                        } else if let i = index[other] {
                            candidates[i].append(Candidate(edge: edge, right: vertex, reversed: true))
                        }
                    }
                }
                self.candidates = candidates
                matchedEdges = Array(repeating: nil, count: left.count)
                depth = []
                cursor = []
            }

            mutating func buildLayers(partners: some PropertyMap<Vertex, Vertex?>, observation: AlgorithmObservation<Event>?) -> Bool {
                depth = Array(repeating: .max, count: left.count)
                cursor = Array(repeating: 0, count: left.count)
                shortest = .max
                var queue: [Int] = []
                for i in left.indices where partners[left[i]] == nil {
                    depth[i] = 0
                    queue.append(i)
                }
                var head = 0
                while head < queue.count {
                    let i = queue[head]
                    head += 1
                    if depth[i] >= shortest { break }
                    observation?.receive(.vertexExamined(left[i]))
                    for candidate in candidates[i] {
                        observation?.receive(.edgeExamined(candidate.edge))
                        if let partner = partners[candidate.right], let next = index[partner] {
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

            mutating func augment(
                from root: Int,
                partners: inout some MutablePropertyMap<Vertex, Vertex?>,
                observation: AlgorithmObservation<Event>?
            ) -> Bool {
                var path = [root]
                while let i = path.last {
                    guard cursor[i] < candidates[i].count else {
                        depth[i] = .max
                        path.removeLast()
                        continue
                    }
                    let candidate = candidates[i][cursor[i]]
                    cursor[i] += 1
                    if let partner = partners[candidate.right], let next = index[partner] {
                        if depth[next] == depth[i] + 1 { path.append(next) }
                    } else if depth[i] + 1 == shortest {
                        if let observation {
                            var edges: [Edge] = []
                            for step in path {
                                if let old = matchedEdges[step] { edges.append(old) }
                                edges.append(candidates[step][cursor[step] - 1].edge)
                            }
                            observation.receive(.augmentingPathFound(edges))
                            observation.receive(.matchingAugmentationStarted(edges))
                        }
                        for step in path {
                            let selected = candidates[step][cursor[step] - 1]
                            partners[left[step]] = selected.right
                            partners[selected.right] = left[step]
                            matchedEdges[step] = selected.edge
                            depth[step] = .max
                            observation?.receive(.matchingUpdated(selected.update(with: left[step])))
                        }
                        return true
                    }
                }
                return false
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

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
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
