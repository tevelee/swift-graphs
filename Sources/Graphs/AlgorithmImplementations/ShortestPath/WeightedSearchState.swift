#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // Bellman-Ford can traverse a negative cycle many times before the final
    // cycle check. Keep the signed number of integer wraps alongside the low
    // word, so the order of those distances remains exact across a wrap.
    @usableFromInline
    struct RelaxationDistance<Weight: AdditiveArithmetic & Comparable>: Comparable, AdditiveArithmetic {
        @usableFromInline let wraps: Int
        @usableFromInline let value: Weight

        @inlinable
        init(_ value: Weight, wraps: Int = 0) {
            self.value = value
            self.wraps = wraps
        }

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.wraps == rhs.wraps ? lhs.value < rhs.value : lhs.wraps < rhs.wraps
        }

        @inlinable static var zero: Self { Self(.zero) }

        @inlinable
        static func + (lhs: Self, rhs: Self) -> Self {
            lhs.combining(rhs, subtracting: false)
        }

        @inlinable
        static func - (lhs: Self, rhs: Self) -> Self {
            lhs.combining(rhs, subtracting: true)
        }

        @inlinable
        func combining(_ other: Self, subtracting: Bool) -> Self {
            let high = subtracting ? wraps - other.wraps : wraps + other.wraps
            func combine<Integer: FixedWidthInteger>(_ lhs: Integer) -> Self {
                guard let rhs = other.value as? Integer else { preconditionFailure("Distance types must match") }
                let (low, overflow) = subtracting ? lhs.subtractingReportingOverflow(rhs) : lhs.addingReportingOverflow(rhs)
                guard let result = low as? Weight else { preconditionFailure("Sum and distance types must match") }
                // Subtracting a positive value borrows one word. Subtracting a negative one carries.
                guard overflow else { return Self(result, wraps: high) }
                let carry = rhs < 0 ? -1 : 1
                return Self(result, wraps: subtracting ? high - carry : high + carry)
            }
            if let integer = value as? any FixedWidthInteger { return combine(integer) }
            return Self(subtracting ? value - other.value : value + other.value)
        }

        @inlinable
        var cost: Cost<Weight> {
            wraps == 0 ? .finite(value) : .infinite
        }
    }

    extension Cost where Weight: AdditiveArithmetic & Comparable {
        @inlinable
        func addingNonnegative(_ weight: Weight) -> Self {
            guard case .finite(let distance) = self else { return .infinite }
            return (RelaxationDistance(distance) + RelaxationDistance(weight)).cost
        }
    }

    /// The two iterators publish distinct public event types at the same transitions.
    @usableFromInline
    protocol WeightedSearchEvent {
        associatedtype Vertex
        associatedtype Edge
        associatedtype Weight

        static func vertexExamined(_ vertex: Vertex) -> Self
        static func edgeExamined(_ edge: Edge) -> Self
        static func edgeRelaxed(_ relaxation: EdgeRelaxation<Edge, Weight>) -> Self
        static func edgeNotRelaxed(_ edge: Edge) -> Self
        static func vertexFinished(_ vertex: Vertex) -> Self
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

        @usableFromInline var expansions = SearchBudget()

        /// Check the step before reading its weight and the accumulated distance before computing a priority.
        @inlinable
        func candidate(
            from source: G.VertexDescriptor,
            at distance: Cost<EdgeWeight.Distance>,
            via edge: G.EdgeDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G
        ) -> EdgeWeight.Distance? {
            if let allows, !allows(source, destination) { return nil }
            guard case .finite(let total) = distance.addingNonnegative(weight.costToExplore(edge, graph).distance) else { return nil }
            if let maximumCost, total > maximumCost { return nil }
            return total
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
        @usableFromInline var queue = PriorityQueue<Dijkstra<G, EdgeWeight>.PriorityItem>()
        @usableFromInline var settled = Set<G.VertexDescriptor>()
        @usableFromInline var labels = WeightedSearchLabels<G.VertexDescriptor, G.EdgeDescriptor, Weight>()

        @inlinable
        init(graph: G, source: G.VertexDescriptor, weight: CostDefinition<G, EdgeWeight>, initialDistance: Weight = .zero) {
            self.graph = graph
            self.source = source
            self.configuration = .init(weight)
            labels.record(initialDistance, at: source)
            queue.enqueue(.init(vertex: source, cost: .finite(initialDistance)))
        }

        @inlinable
        mutating func next<Event: WeightedSearchEvent>(
            skippingSettledDestinations: Bool,
            observation: AlgorithmObservation<Event>?
        ) -> G.VertexDescriptor?
        where Event.Vertex == G.VertexDescriptor, Event.Edge == G.EdgeDescriptor, Event.Weight == Weight {
            guard configuration.expansions.take() else { return nil }
            while let item = queue.dequeue() {
                guard !settled.contains(item.vertex) else { continue }
                if skippingSettledDestinations && item.cost != labels.distance(to: item.vertex) { continue }

                observation?.receive(.vertexExamined(item.vertex))
                for edge in graph.outgoingEdges(of: item.vertex) {
                    observation?.receive(.edgeExamined(edge))
                    guard let next = graph.destination(of: edge) else { continue }
                    if skippingSettledDestinations && settled.contains(next) { continue }

                    if let value = configuration.candidate(from: item.vertex, at: item.cost, via: edge, to: next, in: graph),
                        Cost.finite(value) < labels.distance(to: next)
                    {
                        labels.record(value, at: next, via: edge)
                        queue.enqueue(.init(vertex: next, cost: .finite(value)))
                        observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: value)))
                    } else {
                        observation?.receive(.edgeNotRelaxed(edge))
                    }
                }
                settled.insert(item.vertex)
                observation?.receive(.vertexFinished(item.vertex))
                return item.vertex
            }
            return nil
        }
    }
#endif
