#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Iteratively deepens a depth-first search by estimated total cost.
        /// Supply a nonnegative admissible estimate, zero at every matching goal.
        public static func idaStar<G, W>(weight: CostDefinition<G, W>, heuristic: Heuristic<G, W.Distance>) -> Self where Self == IDAStar<G, W> {
            .init(weight: weight, heuristic: heuristic)
        }
    }

    /// IDA* on a finite graph. Keeps only the current simple path and its outgoing iterators.
    /// Observers see each visit, including revisits in later contours.
    public struct IDAStar<G: IncidenceGraph, W: NonnegativeWeight>: ShortestPathUntilAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        let weight: CostDefinition<G, W>
        let heuristic: Heuristic<G, W.Distance>

        private struct Frame {
            var edges: G.OutgoingEdges.Iterator
            let cost: W.Distance
        }

        /// Returns a cheapest representable path to a matching vertex.
        public func shortestPath(
            from source: G.VertexDescriptor,
            until condition: @escaping (G.VertexDescriptor) -> Bool,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> Path<G.VertexDescriptor, G.EdgeDescriptor>? {
            var limit = heuristic.estimatedCost(source, graph)
            while !graph.hasRunOut {
                var nextLimit: W.Distance?
                var branch: Set<G.VertexDescriptor> = [source]
                var steps: [(vertex: G.VertexDescriptor, edge: G.EdgeDescriptor)] = []
                observation?.receive(.vertexExamined(source))
                if condition(source) { return Path(from: source, following: steps) }
                var stack = [Frame(edges: graph.outgoingEdges(of: source).makeIterator(), cost: .zero)]
                while !stack.isEmpty {
                    guard !graph.hasRunOut else { return nil }
                    let top = stack.count - 1
                    guard let edge = stack[top].edges.next() else {
                        stack.removeLast()
                        if let step = steps.popLast() { branch.remove(step.vertex) }
                        continue
                    }
                    guard let vertex = graph.destination(of: edge), !branch.contains(vertex),
                        case .finite(let cost) = Cost.finite(stack[top].cost).addingNonnegative(weight.costToExplore(edge, graph).distance),
                        case .finite(let estimate) = Cost.finite(cost).addingNonnegative(heuristic.estimatedCost(vertex, graph))
                    else { continue }
                    if estimate > limit {
                        nextLimit = min(nextLimit ?? estimate, estimate)
                        continue
                    }
                    steps.append((vertex, edge))
                    observation?.receive(.vertexExamined(vertex))
                    if condition(vertex) { return graph.hasRunOut ? nil : Path(from: source, following: steps) }
                    branch.insert(vertex)
                    stack.append(Frame(edges: graph.outgoingEdges(of: vertex).makeIterator(), cost: cost))
                }
                guard let nextLimit else { return nil }
                limit = nextLimit
            }
            return nil
        }
    }
#endif
