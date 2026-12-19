#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // Keep an extra integer word through comparisons. A losing path may
    // overflow even when all final optima fit in the requested distance type.
    struct OrderedPathRow<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
        var totals: [Vertex: RelaxationDistance<Weight>] = [:]
        var predecessors: [Vertex: [(Vertex, Edge)]] = [:]
    }

    extension DAGPaths: ReplayingRowStrategy {}

    extension DAGPaths where G: TopologicallyOrderedGraph {
        typealias Row = OrderedPathRow<G.VertexDescriptor, G.EdgeDescriptor, Weight>
        typealias Total = RelaxationDistance<Weight>

        func row(
            from source: G.VertexDescriptor,
            in graph: G,
            keepingTies: Bool,
            observation: AlgorithmObservation<Event>?,
            preferring better: (Total, Total) -> Bool
        ) -> Row? {
            var row = Row()
            let complete = graph.topologicalPass(
                in: &row,
                rows: rows,
                label: { state, vertex -> (vertex: G.VertexDescriptor, total: Total)? in
                    if vertex == source { state.totals[vertex] = .zero }
                    guard let total = state.totals[vertex] else { return nil }
                    return (vertex, total)
                },
                send: { state, label, edge, next in
                    observation?.receive(.edgeExamined(edge))
                    guard !graph.hasRunOut else { return false }
                    let candidate = label.total + Total(weight.costToExplore(edge, graph))
                    if let floating = candidate.value as? any BinaryFloatingPoint, !floating.isFinite { return false }
                    if let current = state.totals[next], !better(candidate, current) {
                        if keepingTies && candidate == current {
                            state.predecessors[next, default: []].append((label.vertex, edge))
                        }
                    } else {
                        state.totals[next] = candidate
                        if keepingTies { state.predecessors[next] = [(label.vertex, edge)] }
                    }
                    return true
                }
            )
            return complete && row.totals[source] != nil ? row : nil
        }

        func writeDistances<Map: MutablePropertyMap<G.VertexDescriptor, Weight?>>(
            from source: G.VertexDescriptor,
            in graph: G,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?,
            preferring better: (Total, Total) -> Bool
        ) -> Bool {
            guard let row = row(from: source, in: graph, keepingTies: false, observation: observation, preferring: better) else { return false }
            for total in row.totals.values {
                guard !graph.hasRunOut, total.wraps == 0 else { return false }
            }
            for (vertex, total) in row.totals {
                guard !graph.hasRunOut else { return false }
                distances[vertex] = total.value
            }
            return !graph.hasRunOut
        }
    }

    extension DAGPaths: ShortestDistancesAlgorithm where G: TopologicallyOrderedGraph {
        /// The signed cost type used by this strategy.
        public typealias Distance = Weight

        /// Writes minimum costs into a map initially containing nil at every vertex.
        /// Use the inout overload to distinguish incomplete rows from unreachable vertices.
        public func shortestDistances<Map: MutablePropertyMap<G.VertexDescriptor, Weight?>>(
            from source: G.VertexDescriptor,
            in graph: G,
            storingIn emptyMap: Map,
            observation: AlgorithmObservation<Event>?
        ) -> Map {
            var result = emptyMap
            shortestDistances(from: source, in: graph, storingIn: &result, observation: observation)
            return result
        }

        /// Returns false for a missing source, cancellation, an out-of-range optimum
        /// or a nonfinite floating-point sum. The map must initially read nil everywhere.
        /// Examines only edges whose sources are reachable. Takes O(V + E) expected
        /// time and O(V) auxiliary storage for the extended-range totals.
        @discardableResult
        public func shortestDistances<Map: MutablePropertyMap<G.VertexDescriptor, Weight?>>(
            from source: G.VertexDescriptor,
            in graph: G,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            writeDistances(from: source, in: graph, storingIn: &distances, observation: observation, preferring: { $0 < $1 })
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Uses a graph's supplied topological order to minimize costs, including negative weights.
        @_disfavoredOverload
        public static func dag<G: TopologicallyOrderedGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }
    }
#endif
