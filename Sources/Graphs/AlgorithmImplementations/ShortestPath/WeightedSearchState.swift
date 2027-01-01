#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    extension Cost where Weight: AdditiveArithmetic & Comparable {
        @inlinable
        func addingNonnegative(_ weight: Weight) -> Self {
            guard case .finite(let distance) = self else { return .infinite }
            return (RelaxationDistance(distance) + RelaxationDistance(weight)).cost
        }
    }

    /// Rules shared by weighted goal queries, distance maps and lazy searches.
    @usableFromInline
    struct WeightedSearchConfiguration<G: IncidenceGraph, EdgeWeight: NonnegativeWeight> {
        @usableFromInline var allows: ((G.VertexDescriptor, G.VertexDescriptor) -> Bool)?
        @usableFromInline let weight: CostDefinition<G, EdgeWeight>
        @usableFromInline var maximumCost: EdgeWeight.Distance?

        @inlinable
        init(_ weight: CostDefinition<G, EdgeWeight>) {
            self.weight = weight
        }

        @usableFromInline let cancellation = GraphCancellation(G.self)
        @usableFromInline var expansions = SearchBudget()
        @usableFromInline var rows: SearchRows<G>?

        // Specialization can fold these checks away. Built-in arithmetic and hashing
        // cannot call client code, so one cancellation poll covers consecutive operations.
        @inlinable var simpleDistance: Bool {
            typealias Distance = EdgeWeight.Distance
            return Distance.self == UInt.self || Distance.self == Int.self || Distance.self == Float.self || Distance.self == Double.self
        }

        /// Check the step before reading its weight and the accumulated distance before computing a priority.
        @inlinable
        func candidate(
            from source: G.VertexDescriptor,
            at distance: Cost<EdgeWeight.Distance>,
            via edge: G.EdgeDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G
        ) -> EdgeWeight.Distance? {
            guard !cancellation.hasRunOut else { return nil }
            if let allows, !allows(source, destination) || cancellation.hasRunOut { return nil }
            // The weight, its distance projection and arithmetic can each run client code.
            let step = weight.costToExplore(edge, graph)
            if EdgeWeight.self != UInt.self, EdgeWeight.self != Nonnegative<EdgeWeight.Distance>.self, cancellation.hasRunOut { return nil }
            let increment = step.distance
            if !simpleDistance, cancellation.hasRunOut { return nil }
            guard case .finite(let total) = distance.addingNonnegative(increment), !cancellation.hasRunOut else { return nil }
            if let maximumCost, total > maximumCost || (!simpleDistance && cancellation.hasRunOut) { return nil }
            return total
        }
    }

    extension WeightedSearchConfiguration where G.VertexDescriptor: Hashable {
        /// Commit distance and predecessor together. Equal offers keep the first
        /// edge. The caller decides which vertices may be reopened.
        @inlinable
        func relax(
            from source: G.VertexDescriptor,
            at distance: Cost<EdgeWeight.Distance>,
            via edge: G.EdgeDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            updating labels: inout WeightedSearchLabels<G.VertexDescriptor, G.EdgeDescriptor, EdgeWeight.Distance>
        ) -> EdgeWeight.Distance? {
            guard let value = candidate(from: source, at: distance, via: edge, to: destination, in: graph) else { return nil }
            let current = labels.distance(to: destination)
            let simpleLabels = G.VertexDescriptor.self == Int.self && simpleDistance
            if !simpleLabels, cancellation.hasRunOut { return nil }
            guard Cost.finite(value) < current else { return nil }
            if !simpleDistance, cancellation.hasRunOut { return nil }
            labels.record(value, at: destination, via: edge)
            if G.VertexDescriptor.self != Int.self, cancellation.hasRunOut { return nil }
            return value
        }
    }

    /// The queue and relaxation state for a single lazy, nonnegative-weight search.
    @usableFromInline
    struct WeightedSearchState<G: IncidenceGraph, EdgeWeight: NonnegativeWeight>
    where G.VertexDescriptor: Hashable {
        @usableFromInline typealias Weight = EdgeWeight.Distance

        @usableFromInline let graph: G
        @usableFromInline let source: G.VertexDescriptor
        @usableFromInline var configuration: WeightedSearchConfiguration<G, EdgeWeight>
        @usableFromInline var queue = Heap<DijkstraVisits<G, EdgeWeight>.PriorityItem>()
        @usableFromInline var origins: [G.VertexDescriptor: G.VertexDescriptor]?
        @usableFromInline var settled = Set<G.VertexDescriptor>()
        @usableFromInline var labels = WeightedSearchLabels<G.VertexDescriptor, G.EdgeDescriptor, Weight>()

        @inlinable
        init(graph: G, source: G.VertexDescriptor, configuration: WeightedSearchConfiguration<G, EdgeWeight>) {
            self.graph = graph
            self.source = source
            self.configuration = configuration
            guard configuration.expansions.remaining != 0 else { return }
            enqueueRoot(source)
        }

        @inlinable
        mutating func enqueueRoot(_ root: G.VertexDescriptor) {
            let distance = Weight.zero
            labels.record(distance, at: root)
            queue.insert(.init(vertex: root, cost: .finite(distance)))
        }

        @inlinable
        mutating func seedAdditionalRoots(_ roots: ArraySlice<G.VertexDescriptor>) {
            origins = [source: source]
            for root in roots {
                if graph.hasRunOut { break }
                guard labels.distance(to: root) == .infinite else { continue }
                origins?[root] = root
                enqueueRoot(root)
            }
        }

        // Every discovered vertex must have settled. Superseded heap entries can remain.
        @usableFromInline var exhausted: Bool {
            !settled.isEmpty && settled.count == labels.byVertex.count
        }

        @inlinable
        mutating func settleNext() -> DijkstraVisits<G, EdgeWeight>.PriorityItem? {
            guard configuration.expansions.take() else { return nil }
            while !configuration.cancellation.hasRunOut, let item = queue.popMin() {
                // Each improvement queues a strictly cheaper entry. It settles first,
                // so the set also rejects every stale entry for this vertex.
                // Extraction settles the vertex, including for self-loops in its own row.
                guard settled.insert(item.vertex).inserted else { continue }
                return configuration.cancellation.hasRunOut ? nil : item
            }
            return nil
        }

        @inlinable
        mutating func relax(_ edge: G.EdgeDescriptor, from item: DijkstraVisits<G, EdgeWeight>.PriorityItem, to next: G.VertexDescriptor) -> Weight? {
            guard let cost = configuration.relax(from: item.vertex, at: item.cost, via: edge, to: next, in: graph, updating: &labels) else { return nil }
            let origin = origins?[item.vertex] ?? source
            origins?[next] = origin
            queue.insert(.init(vertex: next, cost: .finite(cost)))
            return cost
        }

        @inlinable
        mutating func next(
            skippingSettledDestinations: Bool,
            observation: AlgorithmObservation<Dijkstra<G, EdgeWeight>.Event>?,
            expandingGoal: Bool = true,
            includingEdge: (G.EdgeDescriptor) -> Bool = { _ in true },
            until isGoal: (G.VertexDescriptor) -> Bool = { _ in true }
        ) -> G.VertexDescriptor? {
            let cancellation = configuration.cancellation
            while let item = settleNext() {
                if !expandingGoal {
                    let matched = isGoal(item.vertex)
                    guard !cancellation.hasRunOut else { return nil }
                    if matched { return item.vertex }
                }

                observation?.receive(.vertexExamined(item.vertex))
                guard !cancellation.hasRunOut else { return nil }
                @inline(__always) func scan(_ edges: some Sequence<G.EdgeDescriptor>) {
                    for edge in edges {
                        guard !cancellation.hasRunOut else { return }
                        guard includingEdge(edge) else { continue }
                        observation?.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return }
                        guard let next = graph.destination(of: edge) else { continue }
                        if skippingSettledDestinations && settled.contains(next) { continue }

                        if let value = relax(edge, from: item, to: next) {
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: value)))
                        } else {
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeNotRelaxed(edge))
                        }
                    }
                }
                if let rows = configuration.rows, SearchRows<G>.needsReplay {
                    scan(rows.edges(of: item.vertex, in: graph, cancellation: cancellation))
                } else {
                    scan(graph.outgoingEdges(of: item.vertex))
                }
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.vertexFinished(item.vertex))
                guard !cancellation.hasRunOut else { return nil }
                if expandingGoal && isGoal(item.vertex) { return cancellation.hasRunOut ? nil : item.vertex }
            }
            return nil
        }
    }

    extension WeightedSearchConfiguration where G.VertexDescriptor: Hashable {
        // A one-shot query can stop on extraction. Observers still receive the
        // complete visit, including the goal's outgoing edges, before the predicate.
        @inlinable
        func firstGoal(
            from source: G.VertexDescriptor,
            until isGoal: (G.VertexDescriptor) -> Bool,
            in graph: G,
            skippingSettledDestinations: Bool,
            observation: AlgorithmObservation<Dijkstra<G, EdgeWeight>.Event>?,
            includingEdge: (G.EdgeDescriptor) -> Bool = { _ in true }
        ) -> DijkstraVisits<G, EdgeWeight>.Visit? {
            var state = WeightedSearchState(graph: graph, source: source, configuration: self)
            guard
                let goal = state.next(
                    skippingSettledDestinations: skippingSettledDestinations,
                    observation: observation,
                    expandingGoal: observation != nil,
                    includingEdge: includingEdge,
                    until: isGoal
                )
            else { return nil }
            return .init(source: source, currentVertex: goal, labels: state.labels)
        }
    }
#endif
