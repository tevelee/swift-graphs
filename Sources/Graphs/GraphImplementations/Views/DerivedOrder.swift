#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    // A closed walk through states would project to a closed walk of the same
    // length in the base. The state space itself need not be enumerable.
    extension StateExpandedGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

    // Every step advances the left factor or keeps it fixed and advances the
    // right factor. A lexicographic step can reset the right coordinate, so the
    // left order must be the outer one.
    extension CartesianProductGraph: DirectedAcyclicGraph where G: DirectedAcyclicGraph, H: DirectedAcyclicGraph {}
    extension TensorProductGraph: DirectedAcyclicGraph where G: DirectedAcyclicGraph, H: DirectedAcyclicGraph {}
    extension StrongProductGraph: DirectedAcyclicGraph where G: DirectedAcyclicGraph, H: DirectedAcyclicGraph {}
    extension LexicographicProductGraph: DirectedAcyclicGraph where G: DirectedAcyclicGraph, H: DirectedAcyclicGraph {}

    @inlinable
    func pairedTopologicalOrder<Left: BidirectionalCollection, Right: BidirectionalCollection>(
        _ left: Left,
        _ right: Right
    ) -> some BidirectionalCollection<Pair<Left.Element, Right.Element>>
    where Left.Element: Hashable, Right.Element: Hashable {
        // Flattening empty rows would walk the whole left order to find the end.
        let rows = right.isEmpty ? left[left.endIndex...] : left[...]
        return rows.lazy.flatMap { first in right.lazy.map { second in Pair(first, second) } }
    }

    extension CartesianProductGraph: TopologicallyOrderedGraph where G: TopologicallyOrderedGraph, H: TopologicallyOrderedGraph {
        /// Pairs the factor orders lazily, varying the right coordinate first.
        @inlinable
        public var topologicalOrder: some BidirectionalCollection<VertexDescriptor> {
            pairedTopologicalOrder(left.topologicalOrder, right.topologicalOrder)
        }
    }

    extension TensorProductGraph: TopologicallyOrderedGraph where G: TopologicallyOrderedGraph, H: TopologicallyOrderedGraph {
        /// Pairs the factor orders lazily, varying the right coordinate first.
        @inlinable
        public var topologicalOrder: some BidirectionalCollection<VertexDescriptor> {
            pairedTopologicalOrder(left.topologicalOrder, right.topologicalOrder)
        }
    }

    extension StrongProductGraph: TopologicallyOrderedGraph where G: TopologicallyOrderedGraph, H: TopologicallyOrderedGraph {
        /// Pairs the factor orders lazily, varying the right coordinate first.
        @inlinable
        public var topologicalOrder: some BidirectionalCollection<VertexDescriptor> {
            pairedTopologicalOrder(left.topologicalOrder, right.topologicalOrder)
        }
    }

    extension LexicographicProductGraph: TopologicallyOrderedGraph where G: TopologicallyOrderedGraph, H: TopologicallyOrderedGraph {
        /// Pairs the factor orders lazily, varying the right coordinate first.
        @inlinable
        public var topologicalOrder: some BidirectionalCollection<VertexDescriptor> {
            pairedTopologicalOrder(left.topologicalOrder, right.topologicalOrder)
        }
    }
#endif
