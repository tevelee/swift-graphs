#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The iterative dominator algorithm of Cooper, Harvey and Kennedy.
    ///
    /// Observers see the initial depth-first traversal of the reachable graph.
    /// Refinement uses only saved predecessor ranks and reads no further rows.
    ///
    /// - Complexity: O(V + E) expected space and O(V + E) expected setup time
    ///   for the reachable vertices and edges. Each refinement pass costs
    ///   O(V + E h), where h is the greatest provisional tree height plus one.
    public struct IterativeDominators<Graph: IncidenceGraph>: DominatorsAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Events from the initial search, including examination of non-tree edges.
        public typealias Event = DepthFirstSearch<Graph>.Event

        /// Creates an iterative dominator strategy.
        public init() {}

        /// Builds the dominance hierarchy from one DFS and repeated parent intersections.
        public func dominatorForest(
            from entries: some Sequence<Graph.VertexDescriptor>,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> DominatorForest<Graph.VertexDescriptor>? {
            let cancellation = GraphCancellation(Graph.self)
            var hierarchy = InlineGraph<Graph.VertexDescriptor, SimpleEdge<Graph.VertexDescriptor>>()
            var search = DepthFirstSearch<Graph>.Forest(graph: graph, observation: observation)
            var postorder: [Graph.VertexDescriptor] = []
            var incidences: [(Graph.VertexDescriptor, Graph.VertexDescriptor)] = []
            var valid = true
            for entry in cancellation.elements(entries) {
                guard !cancellation.hasRunOut else { return nil }
                // A later entry can already have been reached by an earlier one.
                hierarchy.addVertex(entry)
                guard search.startTree(at: entry) else { continue }
                while let step = search.advance(
                    untilEndpoint: { vertex, edge, destination in
                        guard let destination, let source = graph.source(of: edge), !cancellation.hasRunOut,
                            source == vertex, !cancellation.hasRunOut
                        else {
                            valid = false
                            return true
                        }
                        incidences.append((vertex, destination))
                        return false
                    },
                    allowing: { _, _, _ in true }
                ) {
                    guard !cancellation.hasRunOut else { return nil }
                    if case .finished(let vertex) = step { postorder.append(vertex) }
                }
                guard valid else { return nil }
            }

            // Rank zero acts as a common predecessor of all entries. Keeping
            // it out of the graph preserves vertex types and observation order.
            guard !cancellation.hasRunOut else { return nil }
            let order = Array(postorder.reversed())
            let ranks = Dictionary(uniqueKeysWithValues: zip(order, 1...))
            var incoming = Array(repeating: [Int](), count: order.count + 1)
            for entry in hierarchy.vertices() {
                guard !cancellation.hasRunOut, let rank = ranks[entry] else { return nil }
                incoming[rank].append(0)
            }
            for (source, destination) in incidences {
                guard !cancellation.hasRunOut, let parent = ranks[source],
                    !cancellation.hasRunOut, let child = ranks[destination]
                else { return nil }
                incoming[child].append(parent)
            }
            guard let parents = immediateDominators(incoming, cancellation: cancellation) else { return nil }
            for (i, vertex) in order.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                let parent = parents[i + 1]
                if parent == 0 {
                    hierarchy.addVertex(vertex)
                } else {
                    hierarchy.addEdge(from: order[parent - 1], to: vertex)
                }
            }
            let result = hierarchy.rootedForest()
            return cancellation.hasRunOut ? nil : result
        }
    }

    // Every non-entry vertex has a DFS parent earlier in reverse postorder.
    // Back edges can reveal additional paths after that first visit. Intersect
    // predecessor chains until no immediate dominator changes.
    private func immediateDominators(_ incoming: [[Int]], cancellation: GraphCancellation) -> [Int]? {
        var parents = Array(repeating: -1, count: incoming.count)
        parents[0] = 0
        var changed = true
        while changed {
            changed = false
            for vertex in incoming.indices.dropFirst() {
                var candidate = -1
                for predecessor in incoming[vertex] {
                    guard !cancellation.hasRunOut else { return nil }
                    if candidate == 0 { break }
                    guard parents[predecessor] >= 0 else { continue }
                    if candidate == -1 {
                        candidate = predecessor
                        continue
                    }
                    // Every parent step decreases rank. Advance the later
                    // vertex until the two chains meet.
                    var other = predecessor
                    while candidate != other {
                        guard !cancellation.hasRunOut else { return nil }
                        if candidate > other {
                            candidate = parents[candidate]
                        } else {
                            other = parents[other]
                        }
                    }
                }
                guard candidate >= 0 else { return nil }
                if parents[vertex] != candidate {
                    parents[vertex] = candidate
                    changed = true
                }
            }
        }
        return parents
    }

    extension DominatorsAlgorithm {
        /// Finds immediate dominators by intersecting predecessor chains in reverse postorder.
        public static func iterative<G: IncidenceGraph>() -> Self
        where Self == IterativeDominators<G>, G.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
