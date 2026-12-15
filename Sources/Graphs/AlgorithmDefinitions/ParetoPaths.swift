#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// One optimal trade-off, with costs in the same order as the requested objectives.
    public struct ParetoPath<Vertex, Edge, Distance> {
        /// A representative route for this cost vector.
        public let path: Path<Vertex, Edge>
        /// Accumulated costs to minimize.
        public let costs: [Distance]

        /// Pairs a route with its nondominated costs.
        public init(path: Path<Vertex, Edge>, costs: [Distance]) {
            self.path = path
            self.costs = costs
        }
    }

    /// A strategy that yields a single representative of each nondominated cost vector.
    public protocol ParetoPathsAlgorithm<Graph, Distance>: AlgorithmObserving {
        /// Graph on which the routes are computed.
        associatedtype Graph: IncidenceGraph
        /// Common numeric representation of each objective.
        associatedtype Distance
        /// Creates a fresh sequence of trade-offs.
        func paretoPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> AlgorithmResults<ParetoPath<Graph.VertexDescriptor, Graph.EdgeDescriptor, Distance>, Event>
    }

    extension IncidenceGraph {
        /// Enumerates trade-offs. A route is dominated if another is no worse on
        /// every objective and strictly better on at least one.
        public func paretoPaths<A: ParetoPathsAlgorithm>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: A
        )
            -> AlgorithmResults<ParetoPath<VertexDescriptor, EdgeDescriptor, A.Distance>, A.Event> where A.Graph == Self
        {
            strategy.paretoPaths(from: source, to: destination, in: self)
        }
    }

    extension ObservedAlgorithm: ParetoPathsAlgorithm where Base: ParetoPathsAlgorithm {
        /// Forwards strategy observers before sequence observers.
        public func paretoPaths(
            from source: Base.Graph.VertexDescriptor,
            to destination: Base.Graph.VertexDescriptor,
            in graph: Base.Graph
        ) -> AlgorithmResults<ParetoPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Distance>, Base.Event> {
            AlgorithmResults { later in
                base.paretoPaths(from: source, to: destination, in: graph).makeIterator(observation: combinedObservation(later))
            }
        }
    }
#endif
