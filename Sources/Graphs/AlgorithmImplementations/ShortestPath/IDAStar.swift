#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Iteratively deepens a depth-first search by estimated total cost.
        /// Supply a nonnegative admissible estimate, zero at every matching goal.
        /// The search can read a vertex's outgoing edges several times. For
        /// single-pass input, call `memoized()` on the graph before searching.
        @inlinable
        public static func idaStar<G, W>(weight: CostDefinition<G, W>, heuristic: Heuristic<G, W.Distance>) -> Self where Self == IDAStar<G, W> {
            .init(weight: weight, heuristic: heuristic)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func idaStar<G: EdgeValuedGraph>(heuristic: Heuristic<G, G.Payload>) -> Self
        where Self == IDAStar<G, Nonnegative<G.Payload>>, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic)
        }
    }

    /// IDA* on a finite graph. Keeps only the current simple path and its outgoing iterators.
    /// Each visit requires a fresh sequence of outgoing edges, including when
    /// another branch reaches the same vertex within one cost limit.
    /// Observers see each visit, including revisits in later contours.
    public struct IDAStar<G: IncidenceGraph, W: NonnegativeWeight>: ShortestPathUntilAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        @usableFromInline let weight: CostDefinition<G, W>
        @usableFromInline let heuristic: Heuristic<G, W.Distance>

        @inlinable
        init(weight: CostDefinition<G, W>, heuristic: Heuristic<G, W.Distance>) {
            self.weight = weight
            self.heuristic = heuristic
        }

        /// Returns a cheapest representable path to a matching vertex.
        @inlinable
        public func shortestPath(
            from source: G.VertexDescriptor,
            until condition: @escaping (G.VertexDescriptor) -> Bool,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return nil }

            // Both the observer and the goal predicate can cancel the current task.
            // A cancelled visit must neither return a path nor open another row.
            func visit(_ vertex: G.VertexDescriptor) -> Bool? {
                observation?.receive(.vertexExamined(vertex))
                guard !cancellation.hasRunOut else { return nil }
                let matches = condition(vertex)
                return cancellation.hasRunOut ? nil : matches
            }

            var limit = heuristic.estimatedCost(source, graph)
            // Exhausting a contour unwinds every frame and step, leaving only
            // the source in the branch. Keep their storage for the next limit.
            var branch: Set<G.VertexDescriptor> = [source]
            var steps: [(vertex: G.VertexDescriptor, edge: G.EdgeDescriptor)] = []
            var stack: [(edges: G.OutgoingEdges.Iterator, cost: W.Distance)] = []
            while !cancellation.hasRunOut {
                var nextLimit: W.Distance?
                guard let sourceMatches = visit(source) else { return nil }
                if sourceMatches { return GraphPath(from: source, following: steps) }
                stack.append((edges: graph.outgoingEdges(of: source).makeIterator(), cost: .zero))
                while !stack.isEmpty {
                    guard !cancellation.hasRunOut else { return nil }
                    let top = stack.count - 1
                    guard let edge = stack[top].edges.next() else {
                        stack.removeLast()
                        if let step = steps.popLast() { branch.remove(step.vertex) }
                        continue
                    }
                    guard !cancellation.hasRunOut else { return nil }
                    guard let vertex = graph.destination(of: edge), !branch.contains(vertex) else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    let step = weight.costToExplore(edge, graph).distance
                    guard case .finite(let cost) = Cost.finite(stack[top].cost).addingNonnegative(step) else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    let remaining = heuristic.estimatedCost(vertex, graph)
                    guard case .finite(let estimate) = Cost.finite(cost).addingNonnegative(remaining) else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    if estimate > limit {
                        nextLimit = min(nextLimit ?? estimate, estimate)
                        continue
                    }
                    steps.append((vertex, edge))
                    guard let matches = visit(vertex) else { return nil }
                    if matches { return GraphPath(from: source, following: steps) }
                    branch.insert(vertex)
                    stack.append((edges: graph.outgoingEdges(of: vertex).makeIterator(), cost: cost))
                }
                guard let nextLimit else { return nil }
                limit = nextLimit
            }
            return nil
        }
    }
#endif
