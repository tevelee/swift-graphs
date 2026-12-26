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
            let index = graph.centralityIndex()
            let vertices = index.descriptors.elements
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let prepared = rowListingBinding(for: search, of: Vertex.self)?(vertices) ?? search
            // Allocate once for the whole run. Only the search result uses descriptor keys.
            let count = vertices.count
            var scores = Array(repeating: 0.0, count: count)
            var pathCounts = Array(repeating: ShortestPathCount(0), count: count)
            var predecessors = Array(repeating: [Int](), count: count)
            var dependencies = IndexedPropertyMap<Int, Double>(count: count, repeating: 0)
            var order: [Int] = []
            for (i, source) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
                let row = prepared.shortestPaths(from: source, in: graph, observation: observation)
                guard !cancellation.hasRunOut, row.isComplete, row.source == source, row.distances[source] == .finite(.zero),
                    row.predecessors[source, default: []].isEmpty
                else { return CentralityResult(values: [:]) }

                pathCounts[i] = ShortestPathCount(1)
                order.removeAll(keepingCapacity: true)
                let reachable = row.distances.lazy.filter { $0.value != .infinite && $0.key != source }
                for (vertex, distance) in reachable.sorted(by: { $0.value < $1.value }) {
                    guard let position = index[vertex], let edges = row.predecessors[vertex], !edges.isEmpty else { return CentralityResult(values: [:]) }
                    order.append(position)
                    for edge in edges {
                        guard !cancellation.hasRunOut, graph.destination(of: edge) == vertex,
                            !cancellation.hasRunOut, let parent = graph.source(of: edge), !cancellation.hasRunOut,
                            let previous = row.distances[parent], previous < distance, let predecessor = index[parent]
                        else { return CentralityResult(values: [:]) }
                        let paths = pathCounts[predecessor]
                        pathCounts[position].add(paths)
                        predecessors[position].append(predecessor)
                    }
                }
                accumulateDependencies(
                    cancellation: cancellation,
                    order: order,
                    predecessors: { predecessors[$0] },
                    pathCounts: { pathCounts[$0] },
                    dependencies: &dependencies,
                    addScore: { scores[$0] += $1 }
                )
                guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
                // The source receives dependencies but is outside the distance order.
                dependencies[i] = 0
                pathCounts[i] = ShortestPathCount(0)
                for vertex in order {
                    dependencies[vertex] = 0
                    pathCounts[vertex] = ShortestPathCount(0)
                    predecessors[vertex].removeAll(keepingCapacity: true)
                }
            }
            let values = Dictionary(uniqueKeysWithValues: zip(vertices, scores))
            // Small graphs still need valid rows, but have no intermediate vertices to normalize.
            guard vertices.count > 2 else { return CentralityResult(values: values, vertices: vertices) }
            return betweennessScores(values, vertices: vertices, normalized: normalized, isDirected: isDirected)
        }
    }

    extension PredecessorBetweennessCentrality: Sendable where Search: Sendable {}
#endif
