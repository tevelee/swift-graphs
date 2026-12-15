#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ParetoPathsAlgorithm {
        /// Minimizes two or more additive nonnegative objectives in the supplied order.
        public static func multiObjectiveDijkstra<G, W>(
            minimizing first: CostDefinition<G, W>,
            _ second: CostDefinition<G, W>,
            _ additional: CostDefinition<G, W>...
        ) -> Self where Self == MultiObjectiveDijkstra<G, W> {
            .init(objectives: [first, second] + additional)
        }
    }

    /// A label-setting search in lexicographic order. Each vertex may have exponentially
    /// many nondominated labels. Equal vectors share a single label even on zero-cost cycles.
    /// Observers receive the vertex of each accepted label. A sum that overflows is skipped.
    public struct MultiObjectiveDijkstra<G: IncidenceGraph, W: NonnegativeWeight>: ParetoPathsAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        public typealias Distance = W.Distance
        let objectives: [CostDefinition<G, W>]

        private struct Vector: Comparable {
            let costs: [Distance]
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.costs.lexicographicallyPrecedes(rhs.costs) }

            func covers(_ other: Self) -> Bool {
                costs.indices.allSatisfy { costs[$0] <= other.costs[$0] }
            }
        }

        private struct Label {
            let vertex: G.VertexDescriptor
            let arrival: (parent: Int, edge: G.EdgeDescriptor)?
        }

        /// The iterator expands only as far as the next nondominated goal label.
        public func paretoPaths(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G
        )
            -> AlgorithmResults<ParetoPath<G.VertexDescriptor, G.EdgeDescriptor, Distance>, Event>
        {
            AlgorithmResults { observation in
                var queue = HeapFrontier<Label, Vector>()
                var accepted: [G.VertexDescriptor: [Vector]] = [:]
                var history: [Label] = []
                queue.insert(Label(vertex: source, arrival: nil), at: Vector(costs: Array(repeating: .zero, count: objectives.count)))
                return AnyIterator {
                    while !graph.hasRunOut, let (label, vector) = queue.pop() {
                        let vertex = label.vertex
                        // All future extractions are lexicographically at least this large.
                        // An accepted vector therefore never needs to be withdrawn.
                        if accepted[vertex]?.contains(where: { $0.covers(vector) }) == true { continue }
                        accepted[vertex, default: []].append(vector)
                        observation?.receive(.vertexExamined(vertex))
                        if vertex == destination {
                            var steps: [(vertex: G.VertexDescriptor, edge: G.EdgeDescriptor)] = []
                            var cursor = label
                            while let step = cursor.arrival {
                                steps.append((cursor.vertex, step.edge))
                                cursor = history[step.parent]
                            }
                            return ParetoPath(path: Path(from: source, following: steps.reversed()), costs: vector.costs)
                        }
                        let parent = history.count
                        history.append(label)
                        edges: for edge in graph.outgoingEdges(of: vertex) {
                            guard let next = graph.destination(of: edge) else { continue }
                            var costs = vector.costs
                            for i in objectives.indices {
                                let weight = objectives[i].costToExplore(edge, graph).distance
                                guard case .finite(let sum) = Cost.finite(costs[i]).addingNonnegative(weight) else { continue edges }
                                costs[i] = sum
                            }
                            queue.insert(Label(vertex: next, arrival: (parent, edge)), at: Vector(costs: costs))
                        }
                    }
                    return nil
                }
            }
        }
    }
#endif
