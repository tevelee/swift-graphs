#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension AnytimePathAlgorithm {
    /// Starts with weighted A* and halves the inflation toward one. Use an admissible,
    /// nonnegative, integer estimate that is zero at the destination.
    @inlinable
    public static func anytimeAStar<G, W>(
        weight: CostDefinition<G, W>,
        heuristic: Heuristic<G, W.Distance>,
        initialInflation: Int = 3
    ) -> Self where Self == AnytimeAStar<G, W> {
        precondition(initialInflation >= 1)
        return .init(weight: weight, heuristic: heuristic, inflation: initialInflation)
    }

    /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
    @_disfavoredOverload
    @inlinable
    public static func anytimeAStar<G: EdgeValuedGraph>(heuristic: Heuristic<G, G.Payload.Distance>, initialInflation: Int = 3) -> Self
    where Self == AnytimeAStar<G, G.Payload>, G.Payload: NonnegativeWeight {
        precondition(initialInflation >= 1)
        return .init(weight: .value, heuristic: heuristic, inflation: initialInflation)
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension AnytimePathAlgorithm {
    /// Anytime Repairing A* with deferred reopening. Supply a consistent,
    /// nonnegative integer heuristic that is zero at the goal.
    @inlinable
    public static func araStar<G, W>(weight: CostDefinition<G, W>, heuristic: Heuristic<G, W.Distance>, initialInflation: Int = 3) -> Self
    where Self == ARAStar<G, W> {
        precondition(initialInflation >= 1)
        return .init(search: .init(weight: weight, heuristic: heuristic, inflation: initialInflation))
    }

    /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
    @_disfavoredOverload
    @inlinable
    public static func araStar<G: EdgeValuedGraph>(heuristic: Heuristic<G, G.Payload.Distance>, initialInflation: Int = 3) -> Self
    where Self == ARAStar<G, G.Payload>, G.Payload: NonnegativeWeight {
        precondition(initialInflation >= 1)
        return .init(search: .init(weight: .value, heuristic: heuristic, inflation: initialInflation))
    }
}

/// ARA* expands each vertex at most once per inflated pass. Improvements
/// to closed vertices enter INCONS and are merged into OPEN on refinement.
/// Single-pass outgoing edges remain available during later passes.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct ARAStar<G: IncidenceGraph, W: NonnegativeWeight>: AnytimePathAlgorithm
where G.VertexDescriptor: Hashable, W.Distance: FixedWidthInteger {
    public typealias Graph = G
    public typealias Event = RouteSearchEvent<G.VertexDescriptor>
    public typealias Distance = W.Distance
    @usableFromInline let search: AnytimeAStar<G, W>

    @inlinable
    init(search: AnytimeAStar<G, W>) {
        self.search = search
    }

    /// Returns successively better solutions and an optimality certificate.
    @inlinable
    public func pathSolutions(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G
    ) -> AlgorithmResults<PathSolution<G.VertexDescriptor, G.EdgeDescriptor, Distance>, Event> {
        search.pathSolutions(from: source, to: destination, in: graph, repairing: true)
    }
}

/// Anytime weighted A* with immediate reopening. Each pass reuses the pending frontier
/// and best known distances. Each iterator retains single-pass outgoing edges
/// across expansions. Observers receive expanded vertices. Use a finite graph
/// with stable estimates and costs. Unrepresentable route costs are skipped.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct AnytimeAStar<G: IncidenceGraph, W: NonnegativeWeight>: AnytimePathAlgorithm
where G.VertexDescriptor: Hashable, W.Distance: FixedWidthInteger {
    public typealias Graph = G
    public typealias Event = RouteSearchEvent<G.VertexDescriptor>
    public typealias Distance = W.Distance
    @usableFromInline let weight: CostDefinition<G, W>
    @usableFromInline let heuristic: Heuristic<G, Distance>
    @usableFromInline let inflation: Int

    @inlinable
    init(weight: CostDefinition<G, W>, heuristic: Heuristic<G, Distance>, inflation: Int) {
        self.weight = weight
        self.heuristic = heuristic
        self.inflation = inflation
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @usableFromInline
        struct Label: RouteLabel {
            @usableFromInline let vertex: G.VertexDescriptor
            @usableFromInline let cost: Distance
            @usableFromInline let estimate: Distance
            @usableFromInline let arrival: (parent: Int, edge: G.EdgeDescriptor)?

            @inlinable
            init(vertex: G.VertexDescriptor, cost: Distance, estimate: Distance, arrival: (parent: Int, edge: G.EdgeDescriptor)?) {
                self.vertex = vertex
                self.cost = cost
                self.estimate = estimate
                self.arrival = arrival
            }

            @inlinable
            func priority(_ factor: Int) -> Distance {
                if estimate == .zero { return cost }
                guard let multiplier = Distance(exactly: factor) else { return .max }
                let product = estimate.multipliedReportingOverflow(by: multiplier)
                return product.overflow ? .max : aStarPriority(cost, product.partialValue)
            }
        }
    #endif

    /// Yields strictly cheaper routes and a final proof, which may confirm the preceding route.
    @inlinable
    public func pathSolutions(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G
    )
        -> AlgorithmResults<PathSolution<G.VertexDescriptor, G.EdgeDescriptor, Distance>, Event>
    {
        pathSolutions(from: source, to: destination, in: graph, repairing: false)
    }
    @inlinable
    func pathSolutions(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G,
        repairing: Bool
    ) -> AlgorithmResults<PathSolution<G.VertexDescriptor, G.EdgeDescriptor, Distance>, Event> {
        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            AlgorithmResults { observation in
                let cancellation = GraphCancellation(G.self)
                let rows = SearchRows<G>.forReopening()
                var closed = Set<G.VertexDescriptor>()
                var inconsistent = Set<Int>()
                var factor = inflation
                var queue = HeapFrontier<Int, Distance>()
                var pending: Set<Int> = []
                var best: [G.VertexDescriptor: Int] = [:]
                var labels: [Label] = []
                var last: Distance?
                var complete = false

                func offer(_ vertex: G.VertexDescriptor, _ cost: Distance, _ arrival: (Int, G.EdgeDescriptor)?) {
                    guard !cancellation.hasRunOut else { return }
                    if let earlier = best[vertex] {
                        guard cost < labels[earlier].cost else { return }
                        pending.remove(earlier)
                        if repairing { inconsistent.remove(earlier) }
                    }
                    let index = labels.count
                    let estimate = heuristic.estimatedCost(vertex, graph)
                    guard !cancellation.hasRunOut else { return }
                    precondition(estimate >= .zero && (vertex != destination || estimate == .zero))
                    let label = Label(vertex: vertex, cost: cost, estimate: estimate, arrival: arrival)
                    // Keep immutable ancestry even if a predecessor reopens before this route is read.
                    labels.append(label)
                    best[vertex] = index
                    if repairing && closed.contains(vertex) {
                        inconsistent.insert(index)
                        return
                    }
                    pending.insert(index)
                    queue.insert(index, at: label.priority(factor))
                }

                func refine() {
                    factor = max(1, factor / 2)
                    if repairing {
                        pending.formUnion(inconsistent)
                        inconsistent.removeAll(keepingCapacity: true)
                        closed.removeAll(keepingCapacity: true)
                    }
                    queue = .init()
                    for index in pending { queue.insert(index, at: labels[index].priority(factor)) }
                }

                offer(source, .zero, nil)
                return AnyIterator {
                    if complete || cancellation.hasRunOut { return nil }
                    if last != nil { refine() }
                    while !cancellation.hasRunOut {
                        guard let (index, _) = queue.pop() else {
                            guard !inconsistent.isEmpty else { return nil }
                            refine()
                            continue
                        }
                        guard pending.remove(index) != nil else { continue }
                        let label = labels[index]
                        guard let atGoal = cancellation.checkedRead(label.vertex == destination) else { return nil }
                        if atGoal {
                            // A better route must cross OPEN or INCONS with a smaller lower bound.
                            complete =
                                factor == 1
                                || (pending.allSatisfy { labels[$0].priority(1) >= label.cost }
                                    && inconsistent.allSatisfy { labels[$0].priority(1) >= label.cost })
                            if !complete {
                                pending.insert(index)
                                if last == label.cost {
                                    refine()
                                    continue
                                }
                            }
                            last = label.cost
                            let path = label.path(from: source, in: labels)
                            return PathSolution(path: path, cost: label.cost, bound: complete ? 1 : factor)
                        }
                        if repairing && factor > 1 { closed.insert(label.vertex) }
                        observation?.receive(.vertexExamined(label.vertex))
                        guard !cancellation.hasRunOut else { return nil }
                        @inline(__always) func expand(_ edges: some Sequence<G.EdgeDescriptor>) {
                            for edge in edges {
                                guard !cancellation.hasRunOut else { return }
                                guard let next = graph.destination(of: edge), !cancellation.hasRunOut,
                                    case .finite(let cost) = Cost.finite(label.cost).addingNonnegative(weight.costToExplore(edge, graph).distance)
                                else { continue }
                                offer(next, cost, (index, edge))
                            }
                        }
                        if let rows {
                            expand(rows.edges(of: label.vertex, in: graph, cancellation: cancellation))
                        } else {
                            expand(graph.outgoingEdges(of: label.vertex))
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
