#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // A point search can ignore cycles off the route. Whole distance rows
    // need a complete order. Match the event to include observed DAG searches.
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_disfavoredOverload
        @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
        public func shortestDistanceRows<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
            using strategy: A
        ) -> EmptyCollection<DistanceRow<VertexDescriptor, W>> where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
            fatalError("unavailable")
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            @_disfavoredOverload
            @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
            public func eccentricity<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
                of source: VertexDescriptor,
                using strategy: A
            ) -> Cost<W>? where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
                fatalError("unavailable")
            }

            @_disfavoredOverload
            @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
            public func eccentricities<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
                using strategy: A
            ) -> Eccentricities<VertexDescriptor, W> where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
                fatalError("unavailable")
            }

            @_disfavoredOverload
            @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
            public func radius<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
                using strategy: A
            ) -> Cost<W>? where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
                fatalError("unavailable")
            }

            @_disfavoredOverload
            @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
            public func diameter<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
                using strategy: A
            ) -> Cost<W>? where A.Graph == Self, A.Event == DAGPaths<Self, W>.Event {
                fatalError("unavailable")
            }
        }
    #endif
#endif
