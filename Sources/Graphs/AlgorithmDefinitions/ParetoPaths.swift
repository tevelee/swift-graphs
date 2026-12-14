#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// One optimal trade-off, with costs in the same order as the requested objectives.
    public typealias ParetoPath<Vertex, Edge, Distance> = ParetoRoute<Vertex, Edge, [Distance]>
    /// A route with caller-defined objective values.
    public struct ParetoRoute<Vertex, Edge, Costs> {
        /// A representative route for this cost vector.
        public let path: Path<Vertex, Edge>
        /// Accumulated costs to minimize.
        public let costs: Costs

        /// Pairs a route with its nondominated costs.
        public init(path: Path<Vertex, Edge>, costs: Costs) {
            self.path = path
            self.costs = costs
        }
    }

    /// A strategy that yields a single representative of each nondominated cost vector.
    public protocol ParetoPathsAlgorithm<Graph, Distance>: ParetoRouteAlgorithm where Costs == [Distance] {
        /// Common numeric representation of each objective.
        associatedtype Distance
        /// Returns trade-offs with one value per requested objective.
        func paretoPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> AlgorithmResults<ParetoPath<Graph.VertexDescriptor, Graph.EdgeDescriptor, Distance>, Event>
    }
    /// A lazy search for nondominated routes with a typed cost for each label.
    public protocol ParetoRouteAlgorithm<Graph, Costs>: AlgorithmObserving {
        /// Graph on which the routes are computed.
        associatedtype Graph: IncidenceGraph
        /// The accumulated objectives of a route.
        associatedtype Costs
        /// Creates a fresh sequence of trade-offs.
        func paretoPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> AlgorithmResults<ParetoRoute<Graph.VertexDescriptor, Graph.EdgeDescriptor, Costs>, Event>
    }

    extension IncidenceGraph {
        /// Enumerates trade-offs. A route is dominated if another is no worse on
        /// every objective and strictly better on at least one.
        public func paretoPaths<A: ParetoRouteAlgorithm>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: A
        )
            -> AlgorithmResults<ParetoRoute<VertexDescriptor, EdgeDescriptor, A.Costs>, A.Event> where A.Graph == Self
        {
            strategy.paretoPaths(from: source, to: destination, in: self)
        }
    }

    extension ObservedAlgorithm: ParetoPathsAlgorithm where Base: ParetoPathsAlgorithm {
        public typealias Distance = Base.Distance
    }
    extension ObservedAlgorithm: ParetoRouteAlgorithm where Base: ParetoRouteAlgorithm {
        /// Forwards strategy observers before sequence observers.
        public func paretoPaths(
            from source: Base.Graph.VertexDescriptor,
            to destination: Base.Graph.VertexDescriptor,
            in graph: Base.Graph
        ) -> AlgorithmResults<ParetoRoute<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Costs>, Base.Event> {
            AlgorithmResults { later in
                base.paretoPaths(from: source, to: destination, in: graph).makeIterator(observation: combinedObservation(later))
            }
        }
    }
#endif
