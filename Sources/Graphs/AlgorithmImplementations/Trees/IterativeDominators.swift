#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The iterative dominator algorithm of Cooper, Harvey and Kennedy.
    ///
    /// Observers see the initial depth-first traversal of the reachable graph.
    /// Refinement uses only saved predecessor ranks and reads no further rows.
    ///
    /// - Complexity: O(V + E) expected space and O(V + E) expected setup time
    ///   for the reachable vertices and edges. Each refinement pass costs
    ///   O(V + E h), where h is the greatest provisional tree height plus one.
    public struct IterativeDominators<Graph: IncidenceGraph>: DominatorTreeAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Events from the initial search, including examination of non-tree edges.
        public typealias Event = DepthFirstSearch<Graph>.Event

        /// Creates an iterative dominator strategy.
        public init() {}

        /// Builds the dominance hierarchy from one DFS and repeated parent intersections.
        public func dominatorTree(
            from entry: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> DominatorTree<Graph.VertexDescriptor>? {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return nil }
            let search = DFSOrderedSearch<Graph>(order: .postorder)
            let traversal = search.traverse(from: entry, in: graph, observation: observation)
            guard !cancellation.hasRunOut, !traversal.vertices.isEmpty else { return nil }
            let order = Array(traversal.vertices.reversed())
            let ranks = Dictionary(uniqueKeysWithValues: zip(order, order.indices))
            var incoming = Array(repeating: [Int](), count: order.count)
            for edge in traversal.edges {
                guard !cancellation.hasRunOut,
                    let source = graph.source(of: edge), let parent = ranks[source],
                    let destination = graph.destination(of: edge), let child = ranks[destination]
                else { return nil }
                incoming[child].append(parent)
            }
            guard let parents = immediateDominators(incoming, cancellation: cancellation) else { return nil }
            var tree = InlineGraph<Graph.VertexDescriptor, SimpleEdge<Graph.VertexDescriptor>>()
            tree.addVertex(entry)
            for i in order.indices.dropFirst() {
                guard !cancellation.hasRunOut else { return nil }
                tree.addEdge(from: order[parents[i]], to: order[i])
            }
            let result = RootedTree(indexing: tree, from: entry, throughDepth: nil)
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

    extension DominatorTreeAlgorithm {
        /// Finds immediate dominators by intersecting predecessor chains in reverse postorder.
        public static func iterative<G: IncidenceGraph>() -> Self
        where Self == IterativeDominators<G>, G.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
