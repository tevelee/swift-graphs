#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension BidirectionalGraph where Self: VertexListGraph {
        /// Labels vertices in the same weakly connected component with the same integer.
        ///
        /// Labels start at zero in the order components appear in `vertices()`.
        /// Replaces prior labels on graph vertices and leaves other entries alone.
        /// A bidirectional graph uses the map to track visits
        /// without hashing vertices. With only outgoing rows, union-find groups the
        /// vertices first, then writes one final label per vertex.
        ///
        /// On an undirected view, a road kept in either direction connects its endpoints.
        /// Computed properties and outgoing row order do not affect the labels.
        ///
        /// - Returns: The number of components, including isolated vertices.
        /// - Complexity: With constant-time map access and linear row traversal, O(V + E)
        ///   for bidirectional graphs or expected O(V + E α(V)) for union-find.
        ///   The search uses O(V) space. A filter that can split pairs may retain O(V + E)
        ///   input to replay shared rows in both directions.
        @inlinable
        public func labelWeaklyConnectedComponents(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>
        ) -> Int {
            BidirectionalWeakLabels<Self>.label(in: self, vertices: vertices, storingIn: &labels)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Labels vertices in the same weakly connected component with the same integer.
        ///
        /// Labels start at zero in the order components appear in `vertices()`.
        /// Replaces prior labels on graph vertices and leaves other entries alone.
        /// A bidirectional graph uses the map to track visits
        /// without hashing vertices. With only outgoing rows, union-find groups the
        /// vertices first, then writes one final label per vertex.
        ///
        /// On an undirected view, a road kept in either direction connects its endpoints.
        /// Computed properties and outgoing row order do not affect the labels.
        ///
        /// - Returns: The number of components, including isolated vertices.
        /// - Complexity: With constant-time map access and linear row traversal, O(V + E)
        ///   for bidirectional graphs or expected O(V + E α(V)) for union-find.
        ///   The search uses O(V) space. A filter that can split pairs may retain O(V + E)
        ///   input to replay shared rows in both directions.
        @inlinable
        public func labelWeaklyConnectedComponents(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>
        ) -> Int {
            OutgoingWeakLabels<Self>.label(in: self, vertices: vertices, storingIn: &labels)
        }
    }

    @usableFromInline
    enum BidirectionalWeakLabels<Base: BidirectionalGraph & VertexListGraph> {
        @inlinable
        static func label<Vertices: Sequence<Base.VertexDescriptor>>(
            in graph: Base,
            vertices: () -> Vertices,
            storingIn labels: inout some MutablePropertyMap<Base.VertexDescriptor, Int?>
        ) -> Int {
            let cancellation = GraphCancellation(Base.self)
            guard !cancellation.hasRunOut else { return 0 }
            let paired = graph.weakComponentRows()
            guard !cancellation.hasRunOut else { return 0 }
            let roots = Array(vertices())
            let rows = paired ?? graph
            let outgoing = IncidenceVertices<Base.OutgoingEdges, Base.VertexDescriptor>.Endpoints(in: Base.self, endpoint: rows.destination)
            let incoming =
                paired == nil
                ? IncidenceVertices<Base.IncomingEdges, Base.VertexDescriptor>.Endpoints(in: Base.self, endpoint: graph.source)
                : nil
            return graph.visitWeakComponents(roots: roots, storingIn: &labels) { vertex, discover in
                cancellation.forEach(outgoing.vertices(in: rows.outgoingEdges(of: vertex)), discover)
                // A paired row already covers both directions. Otherwise open the
                // incoming row only if discovery finished without cancellation.
                if let incoming {
                    cancellation.forEach(incoming.vertices(in: graph.incomingEdges(of: vertex)), discover)
                }
            }
        }
    }

    extension IncidenceGraph {
        // Prefer a single traversal of a paired row. More complex selections can
        // instead prepare their shared input for separate traversals in each direction.
        @usableFromInline
        func weakComponentRows() -> Self? {
            guard self is any UndirectedIncidenceGraph else { return nil }
            if let rows = filteredWeakRows() { return rows }
            return prepareIncidencePairs() ? self : nil
        }
    }

    // Carry outer edge tests down to the paired rows. Checking either direction
    // separately at each layer could join two vertices even when no edge survives.
    private protocol WeakComponentFilter: IncidenceGraph {
        func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self?
    }

    extension IncidenceGraph {
        // Recover the common descriptor type once per view, outside the row loop.
        fileprivate func filteredWeakRows(keeping next: ((EdgeDescriptor) -> Bool)? = nil) -> Self? {
            guard let filter = self as? any WeakComponentFilter else { return nil }
            func apply<F: WeakComponentFilter>(_ view: F) -> Self? {
                guard let next else { return view.weakRows(keeping: nil) as? Self }
                guard let predicate = next as? (F.EdgeDescriptor) -> Bool else { return nil }
                return view.weakRows(keeping: predicate) as? Self
            }
            return apply(filter)
        }
    }

    extension FilteredGraphView: WeakComponentFilter where Base: BidirectionalGraph, Base.EdgeDescriptor: OrientedIncidence {
        fileprivate func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self? {
            let keep: (EdgeDescriptor) -> Bool = { edge in
                guard !cancellation.hasRunOut else { return false }
                guard let next else { return includeEdge(edge) }
                let visible = filtersOnlyEdges ? includeEdge(edge) : visibleEndpoints(of: edge) != nil
                return visible && !cancellation.hasRunOut && next(edge)
            }
            if let rows = base.filteredWeakRows(keeping: keep) {
                // The inner row has already applied this edge test.
                var view = Self(base: rows, includeVertex: includeVertex, includeEdge: { _ in true })
                view.cancellation = cancellation
                view.includeEndpoint = includeEndpoint
                view.remainingVertexRule = remainingVertexRule
                return view
            }
            // Weak labels need both incidences, but their row orders may differ.
            guard base.prepareIncidencePairs() else { return nil }
            guard filtersEdges || next != nil else { return self }
            var view = Self(base: base, includeVertex: includeVertex) { edge in
                keep(edge) || (!cancellation.hasRunOut && keep(edge.opposite))
            }
            view.inputs = inputs
            view.cancellation = cancellation
            view.includeEndpoint = includeEndpoint
            view.remainingVertexRule = remainingVertexRule
            return view
        }
    }

    extension CancellableGraphView: WeakComponentFilter where Base: WeakComponentFilter {
        fileprivate func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self? { readingBase.weakRows(keeping: next).map { Self(base: $0) } }
    }

    extension ReversedGraphView: WeakComponentFilter where Base: WeakComponentFilter & BidirectionalGraph {
        fileprivate func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self? { base.weakRows(keeping: next).map { Self(base: $0) } }
    }

    extension ComputedEdgePropertyGraph: WeakComponentFilter where Base: WeakComponentFilter {
        fileprivate func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self? { base.weakRows(keeping: next).map { Self(base: $0, compute: compute) } }
    }

    extension ComputedVertexPropertyGraph: WeakComponentFilter where Base: WeakComponentFilter {
        fileprivate func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self? { base.weakRows(keeping: next).map { Self(base: $0, compute: compute) } }
    }

    extension OrderedIncidences: WeakComponentFilter where Base: WeakComponentFilter {
        fileprivate func weakRows(keeping next: ((EdgeDescriptor) -> Bool)?) -> Self? {
            // Labels follow vertex order. A comparator for the original selection
            // cannot be asked to compare the opposite incidences added here.
            base.weakRows(keeping: next).map { Self(base: $0, cancellation: cancellation) { _, _ in } }
        }
    }

    @usableFromInline
    enum OutgoingWeakLabels<Base: IncidenceGraph> where Base.VertexDescriptor: Hashable {
        @inlinable
        static func label<Vertices: Sequence<Base.VertexDescriptor>>(
            in graph: Base,
            vertices: () -> Vertices,
            storingIn labels: inout some MutablePropertyMap<Base.VertexDescriptor, Int?>
        ) -> Int {
            let cancellation = GraphCancellation(Base.self)
            var sets = DisjointSets(vertices())
            sets.joinEdges(in: graph)
            guard !cancellation.hasRunOut else { return 0 }
            sets.forEachLabel { vertex, label in
                guard !cancellation.hasRunOut else { return false }
                labels[vertex] = label
                return true
            }
            return cancellation.hasRunOut ? 0 : sets.componentCount
        }
    }

    extension IncidenceGraph where Self: VertexListGraph {
        /// Clear stale entries before using the label map as the discovery set. Label on push
        /// so that parallel edges can never put the same vertex on the stack twice.
        @inlinable
        @discardableResult
        func visitWeakComponents(
            roots: [VertexDescriptor],
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>,
            forEachNeighbor: (VertexDescriptor, (VertexDescriptor) -> Void) -> Void
        ) -> Int {
            var count = 0
            var pending: [VertexDescriptor] = []
            let cancellation = GraphCancellation(Self.self)
            for vertex in roots {
                guard !cancellation.hasRunOut else { return 0 }
                labels[vertex] = nil
            }
            for root in roots {
                guard !cancellation.hasRunOut else { break }
                guard labels[root] == nil else { continue }
                guard !cancellation.hasRunOut else { break }
                visitWeakComponent(from: root, index: count, storingIn: &labels, pending: &pending, forEachNeighbor: forEachNeighbor, visit: { _ in })
                count += 1
            }
            return cancellation.hasRunOut ? 0 : count
        }

        @inlinable
        func visitWeakComponent<Key>(
            from root: Key,
            index: Int,
            storingIn labels: inout some MutablePropertyMap<Key, Int?>,
            pending: inout [Key],
            forEachNeighbor: (Key, (Key) -> Void) -> Void,
            visit: (Key) -> Void
        ) {
            labels[root] = index
            pending.append(root)
            let cancellation = GraphCancellation(Self.self)
            while !cancellation.hasRunOut, let vertex = pending.popLast() {
                visit(vertex)
                guard !cancellation.hasRunOut else { return }
                forEachNeighbor(vertex) { neighbor in
                    guard !cancellation.hasRunOut, labels[neighbor] == nil, !cancellation.hasRunOut else { return }
                    labels[neighbor] = index
                    pending.append(neighbor)
                }
            }
        }
    }
#endif
