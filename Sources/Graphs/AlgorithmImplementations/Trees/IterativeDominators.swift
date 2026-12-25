#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The iterative dominator algorithm of Cooper, Harvey and Kennedy.
    ///
    /// Observers see the initial depth-first traversal of the reachable graph.
    /// Refinement uses only saved predecessor ranks and reads no further rows.
    ///
    /// - Complexity: O(V + E) expected space and O(V + E) expected setup time
    ///   for the reachable vertices and edges. Each refinement pass costs
    ///   O(V + E h), where h is the greatest provisional tree height plus one.
    public struct IterativeDominators<Graph: IncidenceGraph>: DominatorsAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        /// Events from the initial search, including examination of non-tree edges.
        public typealias Event = DepthFirstSearch<Graph>.Event

        /// Creates an iterative dominator strategy.
        @inlinable
        public init() {}

        /// Builds the dominance hierarchy from one DFS and repeated parent intersections.
        @inlinable
        public func dominatorForest(
            from entries: some Sequence<Graph.VertexDescriptor>,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> DominatorForest<Graph.VertexDescriptor>? {
            let cancellation = GraphCancellation(Graph.self)
            var hierarchy = InlineGraph<Graph.VertexDescriptor, SimpleEdge<Graph.VertexDescriptor>>()
            var search = DepthFirstSearchVisits<Graph>.Forest(graph: graph, observation: observation)
            var postorder: [Graph.VertexDescriptor] = []
            // The active DFS path gives each source a stable integer before its
            // reverse-postorder rank is known. Keep one integer per incidence.
            var active: [Int] = []
            var finishPosition: [Int] = [0]
            var predecessors: [Graph.VertexDescriptor: [Int]] = [:]
            var valid = true
            for entry in cancellation.elements(entries) {
                guard !cancellation.hasRunOut else { return nil }
                // A later entry can already have been reached by an earlier one.
                hierarchy.addVertex(entry)
                // No incoming edge can give an entry a strict dominator.
                predecessors[entry] = [0]
                guard !cancellation.hasRunOut else { return nil }
                guard search.startTree(at: entry) else { continue }
                while let step = search.advance(
                    untilEndpoint: { vertex, edge, destination in
                        guard let parent = active.last, let destination, let source = graph.source(of: edge), !cancellation.hasRunOut,
                            source == vertex, !cancellation.hasRunOut
                        else {
                            valid = false
                            return true
                        }
                        predecessors[destination, default: []].append(parent)
                        return cancellation.hasRunOut
                    },
                    allowing: { _, _, _ in true }
                ) {
                    guard !cancellation.hasRunOut else { return nil }
                    switch step {
                        case .discovered:
                            active.append(finishPosition.count)
                            finishPosition.append(0)
                        case .finished(let vertex):
                            finishPosition[active.removeLast()] = postorder.count
                            postorder.append(vertex)
                    }
                }
                guard valid else { return nil }
            }

            // Rank zero acts as a common predecessor of all entries. Keeping
            // it out of the graph preserves vertex types and observation order.
            guard !cancellation.hasRunOut else { return nil }
            let order = Array(postorder.reversed())
            // Subtracting the finish position from the vertex count gives a
            // one-based rank. Put the virtual predecessor just past the last finish.
            finishPosition[0] = order.count
            var incoming: [[Int]] = [[]]
            incoming.reserveCapacity(order.count + 1)
            for vertex in order {
                guard !cancellation.hasRunOut, var row = predecessors.removeValue(forKey: vertex) else { return nil }
                for i in row.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    row[i] = order.count - finishPosition[row[i]]
                }
                incoming.append(row)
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
    @usableFromInline
    func immediateDominators(_ incoming: [[Int]], cancellation: GraphCancellation) -> [Int]? {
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
        @inlinable
        public static func iterative<G: IncidenceGraph>() -> Self
        where Self == IterativeDominators<G>, G.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
