#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraVisits: EventIterableSearch {
        /// Returns a cursor that suspends at each Dijkstra event.
        @inlinable public func makeEventIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<Event> {
            WeightedSearchEvents.iterator(graph, source, configuration, skippingSettled: false, observation: observation)
        }
    }

    extension UniformCostSearchVisits: EventIterableSearch {
        /// Returns a cursor that skips relaxation of already settled destinations.
        @inlinable public func makeEventIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<Event> {
            WeightedSearchEvents.iterator(graph, source, configuration, skippingSettled: true, observation: observation)
        }
    }

    // Ordinary visits keep the tight row scan. Only event consumers need to
    // retain a row iterator and the pending edge between requests.
    @usableFromInline
    struct WeightedSearchEvents<G: IncidenceGraph, W: NonnegativeWeight> where G.VertexDescriptor: Hashable {
        @usableFromInline typealias Event = Dijkstra<G, W>.Event
        @usableFromInline typealias Item = DijkstraVisits<G, W>.PriorityItem
        @usableFromInline var state: WeightedSearchState<G, W>
        @usableFromInline let skippingSettled: Bool
        @usableFromInline var item: Item?
        @usableFromInline var edges: AnyIterator<G.EdgeDescriptor>?
        @usableFromInline var pending: G.EdgeDescriptor?

        @inlinable
        init(state: WeightedSearchState<G, W>, skippingSettled: Bool) {
            self.state = state
            self.skippingSettled = skippingSettled
        }

        @inlinable
        static func iterator(
            _ graph: G,
            _ source: G.VertexDescriptor,
            _ configuration: WeightedSearchConfiguration<G, W>,
            skippingSettled: Bool,
            observation: AlgorithmObservation<Event>?
        ) -> AnyIterator<Event> {
            var cursor: Self? = Self(state: .init(graph: graph, source: source, configuration: configuration), skippingSettled: skippingSettled)
            return AnyIterator {
                guard let event = cursor?.next() else {
                    cursor = nil
                    return nil
                }
                observation?.receive(event)
                return event
            }
        }

        @inlinable
        mutating func next() -> Event? {
            let cancellation = state.configuration.cancellation
            guard !cancellation.hasRunOut else { return nil }
            guard let item else {
                guard let next = state.settleNext() else { return nil }
                self.item = next
                return .vertexExamined(next.vertex)
            }
            if let edge = pending {
                pending = nil
                if let target = state.graph.destination(of: edge), !cancellation.hasRunOut,
                    !skippingSettled || !state.settled.contains(target)
                {
                    let cost = state.relax(edge, from: item, to: target)
                    guard !cancellation.hasRunOut else { return nil }
                    if let cost { return .edgeRelaxed(.init(edge: edge, newCost: cost)) }
                    return .edgeNotRelaxed(edge)
                }
                guard !cancellation.hasRunOut else { return nil }
            }
            if edges == nil {
                if let rows = state.configuration.rows, SearchRows<G>.needsReplay {
                    edges = AnyIterator(rows.edges(of: item.vertex, in: state.graph, cancellation: cancellation).makeIterator())
                } else {
                    edges = AnyIterator(state.graph.outgoingEdges(of: item.vertex).makeIterator())
                }
            }
            guard !cancellation.hasRunOut else { return nil }
            let edge = edges?.next()
            guard !cancellation.hasRunOut else { return nil }
            if let edge {
                pending = edge
                return .edgeExamined(edge)
            }
            self.item = nil
            edges = nil
            return .vertexFinished(item.vertex)
        }
    }
#endif
