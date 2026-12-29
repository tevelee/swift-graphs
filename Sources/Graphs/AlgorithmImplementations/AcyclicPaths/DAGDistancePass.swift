#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // Keep an extra integer word through comparisons. A losing path may
    // overflow even when all final optima fit in the requested distance type.
    @usableFromInline
    struct OrderedPathLabel<Vertex, Edge, Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline
        typealias Total = RelaxationDistance<Weight>
        @usableFromInline var total: Total
        @usableFromInline var predecessors: [(Vertex, Edge)] = []

        @inlinable
        init(total: Total, predecessors: [(Vertex, Edge)] = []) {
            self.total = total
            self.predecessors = predecessors
        }

        @inlinable
        mutating func extend(_ candidate: Total, from vertex: Vertex, via edge: Edge) {
            if candidate > total {
                total = candidate
                predecessors.removeAll(keepingCapacity: true)
            } else if candidate != total {
                return
            }
            predecessors.append((vertex, edge))
        }
    }

    extension DAGPaths: ReplayingRowStrategy {}

    extension DAGPaths where G: TopologicallyOrderedGraph {
        @usableFromInline
        typealias Total = RelaxationDistance<Weight>
        @usableFromInline
        typealias CriticalLabel = OrderedPathLabel<G.VertexDescriptor, G.EdgeDescriptor, Weight>

        @inlinable
        func criticalLabels(from source: G.VertexDescriptor, in graph: G) -> [G.VertexDescriptor: CriticalLabel]? {
            row(
                from: source,
                in: graph,
                observation: nil,
                initial: { CriticalLabel(total: $0) },
                total: { $0.total },
                relax: { label, candidate, vertex, edge in
                    label.extend(candidate, from: vertex, via: edge)
                }
            )
        }

        // Distance-only queries store just the total. Critical paths also keep every
        // optimal incidence in the same label, so both need one lookup per edge.
        @inlinable
        func row<Label>(
            from source: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?,
            initial: (Total) -> Label,
            total: (Label) -> Total,
            relax: (inout Label, Total, G.VertexDescriptor, G.EdgeDescriptor) -> Void
        ) -> [G.VertexDescriptor: Label]? {
            let cancellation = GraphCancellation(G.self)
            var row: [G.VertexDescriptor: Label] = [:]
            let complete = graph.topologicalPass(
                in: &row,
                rows: rows,
                label: { state, vertex -> (vertex: G.VertexDescriptor, total: Total)? in
                    let isSource = vertex == source
                    guard !cancellation.hasRunOut else { return nil }
                    if isSource {
                        let seed = initial(.zero)
                        state[vertex] = seed
                        return (vertex, total(seed))
                    }
                    guard let value = state[vertex] else { return nil }
                    return (vertex, total(value))
                },
                send: { state, label, edge, next in
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut else { return false }
                    let cost = weight.costToExplore(edge, graph)
                    guard !cancellation.hasRunOut else { return false }
                    let candidate = label.total + Total(cost)
                    guard !cancellation.hasRunOut else { return false }
                    if let floating = candidate.value as? any BinaryFloatingPoint, !floating.isFinite { return false }
                    // The first incidence ties its own initial total.
                    relax(&state[next, default: initial(candidate)], candidate, label.vertex, edge)
                    return true
                }
            )
            // Only the source can seed a row. An empty row means it was absent.
            return complete && !row.isEmpty ? row : nil
        }

        @inlinable
        func writeDistances<Map: MutablePropertyMap<G.VertexDescriptor, Weight?>>(
            from source: G.VertexDescriptor,
            in graph: G,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?,
            preferring better: (Total, Total) -> Bool
        ) -> Bool {
            let result = row(
                from: source,
                in: graph,
                observation: observation,
                initial: { $0 },
                total: { $0 },
                relax: { current, candidate, _, _ in
                    if better(candidate, current) { current = candidate }
                }
            )
            guard let row = result else { return false }
            let cancellation = GraphCancellation(G.self)
            for total in row.values {
                guard !cancellation.hasRunOut, total.wraps == 0 else { return false }
            }
            for (vertex, total) in row {
                guard !cancellation.hasRunOut else { return false }
                distances[vertex] = total.value
            }
            return !cancellation.hasRunOut
        }
    }

    extension DAGPaths: ShortestDistancesAlgorithm where G: TopologicallyOrderedGraph {
        /// The signed cost type used by this strategy.
        public typealias Distance = Weight

        /// Writes minimum costs into a map initially containing nil at every vertex.
        /// Use the inout overload to distinguish incomplete rows from unreachable vertices.
        @inlinable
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
        @inlinable
        public func shortestDistances<Map: MutablePropertyMap<G.VertexDescriptor, Weight?>>(
            from source: G.VertexDescriptor,
            in graph: G,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            writeDistances(from: source, in: graph, storingIn: &distances, observation: observation, preferring: { $0 < $1 })
        }
    }

    extension ShortestDistancesAlgorithm where Self: ShortestPathAlgorithm & LongestPathAlgorithm {
        /// Minimizes signed costs in topological order. Use `acyclicView()` to check the whole graph and reuse its order.
        @_disfavoredOverload
        @inlinable
        public static func dag<G: TopologicallyOrderedGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses stored costs in topological order. Validate with `acyclicView()` and choose a different cost with `.dag(weight:)`.
        @_disfavoredOverload
        @inlinable
        public static func dag<G: TopologicallyOrderedGraph & EdgeValuedGraph>() -> Self
        where Self == DAGPaths<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    // A point query can ignore cycles off the route. A distance row needs a
    // complete order. Match the DAG event so observed strategies get the same hint.
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_disfavoredOverload
        @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
        public func shortestDistances<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
            from source: VertexDescriptor,
            using algorithm: A
        ) -> [VertexDescriptor: W] where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
            fatalError("unavailable")
        }

        @_disfavoredOverload
        @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
        public func shortestDistances<
            W: AdditiveArithmetic & Comparable,
            A: ShortestPathAlgorithm & LongestPathAlgorithm,
            Map: MutablePropertyMap<VertexDescriptor, W?>
        >(
            from source: VertexDescriptor,
            storingIn distances: inout Map,
            using algorithm: A
        ) -> Bool where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
            fatalError("unavailable")
        }
    }
#endif
