#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ParetoRouteAlgorithm {
        /// Uses a typed aggregate, ordered so that dominating labels precede dominated ones.
        /// Extension must preserve dominance, never decrease costs and never improve a
        /// label by cycling. Return nil for an infeasible extension. Equal costs coalesce.
        public static func multiObjectiveDijkstra<G, C>(
            initial: C,
            extending: @escaping (C, G.EdgeDescriptor) -> C?,
            dominates: @escaping (C, C) -> Bool
        ) -> Self where Self == TypedMultiObjectiveDijkstra<G, C> {
            .init(initial: initial, extending: extending, dominates: dominates)
        }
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
    public struct MultiObjectiveDijkstra<G: IncidenceGraph, W: NonnegativeWeight>: ParetoRouteAlgorithm where G.VertexDescriptor: Hashable {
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

        /// The iterator expands only as far as the next nondominated goal label.
        public func paretoPaths(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G
        )
            -> AlgorithmResults<ParetoPath<G.VertexDescriptor, G.EdgeDescriptor, Distance>, Event>
        {
            let initial = Vector(costs: Array(repeating: .zero, count: objectives.count))
            let strategy = TypedMultiObjectiveDijkstra<G, Vector>(
                initial: initial,
                extending: { vector, edge in
                    var costs = vector.costs
                    for i in objectives.indices {
                        let weight = objectives[i].costToExplore(edge, graph).distance
                        guard case .finite(let sum) = Cost.finite(costs[i]).addingNonnegative(weight) else { return nil }
                        costs[i] = sum
                    }
                    return Vector(costs: costs)
                },
                dominates: { $0.covers($1) }
            )
            return strategy.routes(from: source, to: destination, in: graph, project: { $0.costs })
        }
    }

    /// Label-setting multi-objective Dijkstra with custom dominance and a total
    /// order compatible with it. Observers see each accepted vertex.
    public struct TypedMultiObjectiveDijkstra<G: IncidenceGraph, C: Comparable>: ParetoRouteAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Costs = C
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        let initial: C
        let extending: (C, G.EdgeDescriptor) -> C?
        let dominates: (C, C) -> Bool
        private struct Label {
            let vertex: G.VertexDescriptor
            let arrival: (parent: Int, edge: G.EdgeDescriptor)?
        }

        /// Resumes until the next nondominated goal label.
        public func paretoPaths(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G
        ) -> AlgorithmResults<ParetoRoute<G.VertexDescriptor, G.EdgeDescriptor, C>, Event> {
            routes(from: source, to: destination, in: graph, project: { $0 })
        }
        fileprivate func routes<Output>(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            project: @escaping (C) -> Output
        ) -> AlgorithmResults<ParetoRoute<G.VertexDescriptor, G.EdgeDescriptor, Output>, Event> {
            AlgorithmResults { observation in
                var queue = HeapFrontier<Label, C>()
                var accepted: [G.VertexDescriptor: [C]] = [:]
                var history: [Label] = []
                queue.insert(Label(vertex: source, arrival: nil), at: initial)
                return AnyIterator {
                    while !graph.hasRunOut, let (label, vector) = queue.pop() {
                        let vertex = label.vertex
                        // All future extractions are at least this large.
                        // An accepted vector therefore never needs to be withdrawn.
                        if accepted[vertex]?.contains(where: { $0 == vector || dominates($0, vector) }) == true { continue }
                        accepted[vertex, default: []].append(vector)
                        observation?.receive(.vertexExamined(vertex))
                        if vertex == destination {
                            var steps: [(vertex: G.VertexDescriptor, edge: G.EdgeDescriptor)] = []
                            var cursor = label
                            while let step = cursor.arrival {
                                steps.append((cursor.vertex, step.edge))
                                cursor = history[step.parent]
                            }
                            return ParetoRoute(path: Path(from: source, following: steps.reversed()), costs: project(vector))
                        }
                        let parent = history.count
                        history.append(label)
                        for edge in graph.outgoingEdges(of: vertex) {
                            guard let next = graph.destination(of: edge) else { continue }
                            guard let costs = extending(vector, edge) else { continue }
                            queue.insert(Label(vertex: next, arrival: (parent, edge)), at: costs)
                        }
                    }
                    return nil
                }
            }
        }
    }
#endif
