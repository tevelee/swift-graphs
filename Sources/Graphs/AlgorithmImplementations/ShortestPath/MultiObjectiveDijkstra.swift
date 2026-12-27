#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension ParetoRouteAlgorithm {
    /// Uses a typed aggregate, ordered so that dominating labels precede dominated ones.
    /// Extension must preserve dominance, never decrease costs and never improve a
    /// label by cycling. Return nil for an infeasible extension. Equal costs coalesce.
    @inlinable
    public static func multiObjectiveDijkstra<G, C>(
        initial: C,
        extending: @escaping (C, G.EdgeDescriptor) -> C?,
        dominates: @escaping (C, C) -> Bool
    ) -> Self where Self == TypedMultiObjectiveDijkstra<G, C> {
        .init(initial: initial, extending: extending, dominates: dominates)
    }
    /// Minimizes two or more additive nonnegative objectives in the supplied order.
    @inlinable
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
/// Each iterator retains single-pass outgoing edges for later labels at the same vertex.
/// Observers receive the vertex of each accepted label. A sum that overflows is skipped.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct MultiObjectiveDijkstra<G: IncidenceGraph, W: NonnegativeWeight>: ParetoRouteAlgorithm where G.VertexDescriptor: Hashable {
    public typealias Graph = G
    public typealias Event = RouteSearchEvent<G.VertexDescriptor>
    /// The type in which each objective adds up.
    public typealias Distance = W.Distance
    @usableFromInline let objectives: [CostDefinition<G, W>]

    @inlinable
    init(objectives: [CostDefinition<G, W>]) {
        self.objectives = objectives
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @usableFromInline
        struct Vector: Comparable {
            @usableFromInline let costs: [Distance]

            @inlinable
            init(costs: [Distance]) {
                self.costs = costs
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.costs.lexicographicallyPrecedes(rhs.costs) }

            @inlinable
            func covers(_ other: Self) -> Bool {
                costs.indices.allSatisfy { costs[$0] <= other.costs[$0] }
            }
        }
    #endif

    /// The iterator expands only as far as the next nondominated goal label.
    @inlinable
    public func paretoPaths(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G
    )
        -> AlgorithmResults<ParetoPath<G.VertexDescriptor, G.EdgeDescriptor, Distance>, Event>
    {
        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            let cancellation = GraphCancellation(G.self)
            let initial = Vector(costs: Array(repeating: .zero, count: objectives.count))
            let strategy = TypedMultiObjectiveDijkstra<G, Vector>(
                initial: initial,
                extending: { vector, edge in
                    var costs = vector.costs
                    for i in objectives.indices {
                        guard !cancellation.hasRunOut else { return nil }
                        let weight = objectives[i].costToExplore(edge, graph).distance
                        guard case .finite(let sum) = Cost.finite(costs[i]).addingNonnegative(weight) else { return nil }
                        costs[i] = sum
                    }
                    return Vector(costs: costs)
                },
                dominates: { $0.covers($1) }
            )
            return strategy.routes(from: source, to: destination, in: graph, project: { $0.costs })
        #else
            disabledTrait()
        #endif
    }
}

/// Label-setting multi-objective Dijkstra with custom dominance and a total
/// order compatible with it. Observers see each accepted vertex. Each iterator
/// retains single-pass outgoing edges and extends each accepted label separately.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct TypedMultiObjectiveDijkstra<G: IncidenceGraph, C: Comparable>: ParetoRouteAlgorithm where G.VertexDescriptor: Hashable {
    public typealias Graph = G
    public typealias Costs = C
    public typealias Event = RouteSearchEvent<G.VertexDescriptor>
    @usableFromInline let initial: C
    @usableFromInline let extending: (C, G.EdgeDescriptor) -> C?
    @usableFromInline let dominates: (C, C) -> Bool

    @inlinable
    init(initial: C, extending: @escaping (C, G.EdgeDescriptor) -> C?, dominates: @escaping (C, C) -> Bool) {
        self.initial = initial
        self.extending = extending
        self.dominates = dominates
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @usableFromInline
        struct Label: RouteLabel {
            @usableFromInline let vertex: G.VertexDescriptor
            @usableFromInline let arrival: (parent: Int, edge: G.EdgeDescriptor)?

            @inlinable
            init(vertex: G.VertexDescriptor, arrival: (parent: Int, edge: G.EdgeDescriptor)?) {
                self.vertex = vertex
                self.arrival = arrival
            }
        }
    #endif

    /// Resumes until the next nondominated goal label.
    @inlinable
    public func paretoPaths(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G
    ) -> AlgorithmResults<ParetoRoute<G.VertexDescriptor, G.EdgeDescriptor, C>, Event> {
        routes(from: source, to: destination, in: graph, project: { $0 })
    }
    @inlinable
    func routes<Output>(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G,
        project: @escaping (C) -> Output
    ) -> AlgorithmResults<ParetoRoute<G.VertexDescriptor, G.EdgeDescriptor, Output>, Event> {
        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            AlgorithmResults { observation in
                let cancellation = GraphCancellation(G.self)
                let rows = SearchRows<G>.forReopening()
                var queue = HeapFrontier<Label, C>()
                var accepted: [G.VertexDescriptor: [C]] = [:]
                var history: [Label] = []
                queue.insert(Label(vertex: source, arrival: nil), at: initial)
                return AnyIterator {
                    while !cancellation.hasRunOut, let (label, vector) = queue.pop() {
                        let vertex = label.vertex
                        // All future extractions are at least this large.
                        // An accepted vector therefore never needs to be withdrawn.
                        if accepted[vertex]?.contains(where: { cancellation.hasRunOut || $0 == vector || dominates($0, vector) }) == true { continue }
                        guard !cancellation.hasRunOut else { return nil }
                        accepted[vertex, default: []].append(vector)
                        observation?.receive(.vertexExamined(vertex))
                        guard let atGoal = cancellation.checkedRead(vertex == destination) else { return nil }
                        if atGoal {
                            let path = label.path(from: source, in: history)
                            return ParetoRoute(path: path, costs: project(vector))
                        }
                        let parent = history.count
                        history.append(label)
                        func expand(_ edges: some Sequence<G.EdgeDescriptor>) {
                            for edge in edges {
                                guard !cancellation.hasRunOut else { return }
                                guard let next = graph.destination(of: edge) else { continue }
                                guard !cancellation.hasRunOut else { return }
                                guard let costs = extending(vector, edge) else { continue }
                                guard !cancellation.hasRunOut else { return }
                                queue.insert(Label(vertex: next, arrival: (parent, edge)), at: costs)
                            }
                        }
                        if let rows {
                            expand(rows.edges(of: vertex, in: graph, cancellation: cancellation))
                        } else {
                            expand(graph.outgoingEdges(of: vertex))
                        }
                    }
                    return nil
                }
            }
        #else
            disabledTrait()
        #endif
    }
}
