#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    /// Plans simultaneous trips in input order. Each position is occupied for one time step.
    public protocol MultiAgentPathAlgorithm<Graph>: AlgorithmObserving {
        /// The shared movement graph.
        associatedtype Graph: IncidenceGraph
        /// Returns one schedule per agent, or nil if no plan was found.
        func agentSchedules(
            for trips: [(from: Graph.VertexDescriptor, to: Graph.VertexDescriptor)],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [[Graph.VertexDescriptor]]?
    }

    extension IncidenceGraph {
        /// Routes agents from time zero. Repeated vertices encode waiting. Each agent
        /// stays at its last vertex for the rest of the plan.
        @inlinable
        public func agentSchedules(
            for trips: [(from: VertexDescriptor, to: VertexDescriptor)],
            using strategy: some MultiAgentPathAlgorithm<Self>
        ) -> [[VertexDescriptor]]? {
            strategy.agentSchedules(for: trips, in: self, observation: nil)
        }
    }
    extension ObservedAlgorithm: MultiAgentPathAlgorithm where Base: MultiAgentPathAlgorithm {
        /// Forwards planning events to attached observers.
        @inlinable
        public func agentSchedules(
            for trips: [(from: Base.Graph.VertexDescriptor, to: Base.Graph.VertexDescriptor)],
            in graph: Base.Graph,
            observation: AlgorithmObservation<Base.Event>?
        ) -> [[Base.Graph.VertexDescriptor]]? {
            base.agentSchedules(for: trips, in: graph, observation: combinedObservation(observation))
        }
    }
#endif
