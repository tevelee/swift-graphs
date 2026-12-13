#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // With nonnegative edges, extending an overflowing route can never bring it back into range.
    extension Cost where Weight: AdditiveArithmetic {
        @inlinable
        func addingNonnegative(_ weight: Weight) -> Self {
            guard case .finite(let distance) = self else { return .infinite }
            func add<Integer: FixedWidthInteger>(_ lhs: Integer) -> Self {
                guard let rhs = weight as? Integer else { preconditionFailure("Distance and edge weight types must match") }
                let (sum, overflow) = lhs.addingReportingOverflow(rhs)
                guard !overflow, let value = sum as? Weight else { return .infinite }
                return .finite(value)
            }
            if let integer = distance as? any FixedWidthInteger { return add(integer) }
            return .finite(distance + weight)
        }
    }

    extension Cost where Weight: AdditiveArithmetic & Comparable {
        // A nonnegative step can overflow even when every simple path fits, for example
        // when relaxing the return edge of a cycle. Keep signed decreases unchanged.
        @inlinable
        func addingPathWeight(_ weight: Weight) -> Self {
            weight < .zero ? self + weight : addingNonnegative(weight)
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

    /// The queue and relaxation state for a single lazy, nonnegative-weight search.
    @usableFromInline
    struct WeightedSearchState<G: IncidenceGraph, EdgeWeight: NonnegativeWeight>
    where G.VertexDescriptor: Hashable {
        @usableFromInline typealias Weight = EdgeWeight.Distance

        @usableFromInline let graph: G
        @usableFromInline let source: G.VertexDescriptor
        @usableFromInline let weight: CostDefinition<G, EdgeWeight>
        @usableFromInline var queue = PriorityQueue<Dijkstra<G, EdgeWeight>.PriorityItem>()
        @usableFromInline var settled = Set<G.VertexDescriptor>()
        @usableFromInline var labels = WeightedSearchLabels<G.VertexDescriptor, G.EdgeDescriptor, Weight>()

        @inlinable
        init(graph: G, source: G.VertexDescriptor, weight: CostDefinition<G, EdgeWeight>, initialDistance: Weight = .zero) {
            self.graph = graph
            self.source = source
            self.weight = weight
            labels.record(initialDistance, at: source)
            queue.enqueue(.init(vertex: source, cost: .finite(initialDistance)))
        }

        @inlinable
        mutating func next<Event: WeightedSearchEvent>(
            skippingSettledDestinations: Bool,
            observation: AlgorithmObservation<Event>?
        ) -> G.VertexDescriptor?
        where Event.Vertex == G.VertexDescriptor, Event.Edge == G.EdgeDescriptor, Event.Weight == Weight {
            while let item = queue.dequeue() {
                guard !settled.contains(item.vertex) else { continue }
                if skippingSettledDestinations && item.cost != labels.distance(to: item.vertex) { continue }

                observation?.receive(.vertexExamined(item.vertex))
                for edge in graph.outgoingEdges(of: item.vertex) {
                    observation?.receive(.edgeExamined(edge))
                    guard let next = graph.destination(of: edge) else { continue }
                    if skippingSettledDestinations && settled.contains(next) { continue }

                    let cost = item.cost.addingNonnegative(weight.costToExplore(edge, graph).distance)
                    if cost < labels.distance(to: next), case .finite(let value) = cost {
                        labels.record(value, at: next, via: edge)
                        queue.enqueue(.init(vertex: next, cost: cost))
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
