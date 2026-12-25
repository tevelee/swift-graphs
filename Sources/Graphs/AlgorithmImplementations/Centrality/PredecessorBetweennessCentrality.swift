#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    extension CentralityAlgorithm {
        /// Computes Brandes scores using one complete predecessor search per source.
        /// Built-in searches share the vertex list and retain single-pass outgoing
        /// edges across sources. Edge costs and observations run for each search.
        /// Predecessor distances must strictly increase. Use positive edge costs.
        /// An interrupted or invalid row discards the entire result.
        @inlinable
        public static func betweenness<Search: SingleSourceAllShortestPathsAlgorithm>(
            using search: Search,
            normalized: Bool = true,
            isDirected: Bool = true
        ) -> Self where Self == PredecessorBetweennessCentrality<Search> {
            .init(search: search, normalized: normalized, isDirected: isDirected)
        }
    }

    /// Betweenness from shortest-path predecessor edges, including parallel ties.
    /// Observers receive the events of each underlying search.
    public struct PredecessorBetweennessCentrality<Search: SingleSourceAllShortestPathsAlgorithm>: CentralityAlgorithm {
        public typealias Graph = Search.Graph
        public typealias Event = Search.Event
        @usableFromInline
        typealias Vertex = Graph.VertexDescriptor
        @usableFromInline let search: Search
        @usableFromInline let normalized: Bool
        @usableFromInline let isDirected: Bool

        @inlinable
        init(search: Search, normalized: Bool, isDirected: Bool) {
            self.search = search
            self.normalized = normalized
            self.isDirected = isDirected
        }

        /// Returns raw scores, halving the sum when counting unordered pairs.
        @inlinable
        public func unnormalized() -> Self {
            .init(search: search, normalized: false, isDirected: isDirected)
        }

        /// Returns scores for all vertices, or an empty result if any predecessor search fails.
        @inlinable
        public func centrality(in graph: Graph, observation: AlgorithmObservation<Event>?) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let vertices = graph.centralityIndex().descriptors.elements
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let prepared = rowListingBinding(for: search, of: Vertex.self)?(vertices) ?? search
            var scores = Dictionary(uniqueKeysWithValues: vertices.map { ($0, 0.0) })
            for source in vertices {
                guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
                let row = prepared.shortestPaths(from: source, in: graph, observation: observation)
                guard !cancellation.hasRunOut, row.isComplete, row.source == source, row.distances[source] == .finite(.zero),
                    row.predecessors[source, default: []].isEmpty,
                    accumulate(row, in: graph, into: &scores)
                else { return CentralityResult(values: [:]) }
            }
            // Small graphs still need valid rows, but have no intermediate vertices to normalize.
            guard vertices.count > 2 else { return CentralityResult(values: scores, vertices: vertices) }
            return betweennessScores(scores, vertices: vertices, normalized: normalized, isDirected: isDirected)
        }

        @inlinable
        func accumulate(
            _ row: ShortestPathsWithAllPredecessors<Vertex, Graph.EdgeDescriptor, Search.Weight>,
            in graph: Graph,
            into scores: inout [Vertex: Double]
        ) -> Bool {
            let cancellation = GraphCancellation(Graph.self)
            let reachable = row.distances.filter { $0.key != row.source && $0.value != .infinite }
            let order = reachable.sorted { $0.value < $1.value }.map(\.key)
            var counts = DictionaryPropertyMap<Vertex, ShortestPathCount>(defaultValue: ShortestPathCount(0))
            counts[row.source] = ShortestPathCount(1)
            var predecessors: [Vertex: [Vertex]] = [:]
            for vertex in order {
                guard let edges = row.predecessors[vertex], !edges.isEmpty,
                    let distance = reachable[vertex], scores[vertex] != nil
                else { return false }
                for edge in edges {
                    guard !cancellation.hasRunOut, graph.destination(of: edge) == vertex,
                        !cancellation.hasRunOut, let parent = graph.source(of: edge), !cancellation.hasRunOut,
                        let previous = row.distances[parent], previous < distance
                    else { return false }
                    let count = counts[parent]
                    counts[vertex].add(count)
                    predecessors[vertex, default: []].append(parent)
                }
            }
            var dependencies = DictionaryPropertyMap<Vertex, Double>(defaultValue: 0)
            accumulateDependencies(
                cancellation: cancellation,
                order: order,
                predecessors: { predecessors[$0, default: []] },
                pathCounts: { counts[$0] },
                dependencies: &dependencies,
                addScore: { scores[$0, default: 0] += $1 }
            )
            return !cancellation.hasRunOut
        }
    }

    extension PredecessorBetweennessCentrality: Sendable where Search: Sendable {}
#endif
