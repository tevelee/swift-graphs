#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    /// A route strategy that also reports the absolute arrival time.
    public protocol EarliestArrivalAlgorithm<Graph, Time>: ShortestPathUntilAlgorithm {
        /// Time on the caller's clock.
        associatedtype Time: Comparable
        /// Settles the first matching stop and reconstructs its route.
        func earliestArrival(
            from source: Graph.VertexDescriptor,
            until goal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> (time: Time, path: GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>)?
    }

    extension EarliestArrivalAlgorithm {
        /// Returns only the journey to the first matching stop.
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            earliestArrival(from: source, until: condition, in: graph, observation: observation)?.path
        }
    }

    extension IncidenceGraph where VertexDescriptor: Equatable {
        /// Finds the earliest reachable arrival and its path, including any waiting in the timetable.
        @inlinable
        public func earliestArrival<A: EarliestArrivalAlgorithm<Self, Time>, Time>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: A
        ) -> (time: Time, path: GraphPath<VertexDescriptor, EdgeDescriptor>)? {
            strategy.earliestArrival(from: source, until: { $0 == destination }, in: self, observation: nil)
        }
    }

    extension ObservedAlgorithm: EarliestArrivalAlgorithm where Base: EarliestArrivalAlgorithm {
        /// Preserves the order of strategy observers.
        @inlinable
        public func earliestArrival(
            from source: Base.Graph.VertexDescriptor,
            until goal: (Base.Graph.VertexDescriptor) -> Bool,
            in graph: Base.Graph,
            observation: AlgorithmObservation<Base.Event>?
        ) -> (time: Base.Time, path: GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>)? {
            base.earliestArrival(from: source, until: goal, in: graph, observation: combinedObservation(observation))
        }
    }
#endif
