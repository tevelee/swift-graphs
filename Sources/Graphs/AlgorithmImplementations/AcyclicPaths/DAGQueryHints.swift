#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // A point search can ignore cycles off the route. Whole distance rows
    // need a complete order. Match the event to include observed DAG searches.
    extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        @_disfavoredOverload
        @available(*, unavailable, message: "DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.")
        public func shortestDistancesForAllPairs<W: AdditiveArithmetic & Comparable, A: ShortestPathAlgorithm & LongestPathAlgorithm>(
            repeating strategy: A
        ) -> EmptyCollection<DistanceRow<Base.VertexDescriptor, W>> where A.Graph == Base, A.Event == DAGPaths<Base, W>.Event {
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
