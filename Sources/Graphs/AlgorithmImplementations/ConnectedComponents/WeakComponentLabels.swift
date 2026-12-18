#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension BidirectionalGraph where Self: VertexListGraph {
        /// Labels vertices in the same weakly connected component with the same integer.
        ///
        /// Follows edges in both directions. Labels start at zero in the order components
        /// are encountered in `vertices()`. Replaces any prior label on a graph vertex.
        /// - Returns: The number of components, including isolated vertices.
        /// - Complexity: O(V + E) time with constant-time map access, and O(V) additional space.
        @inlinable
        public func labelWeaklyConnectedComponents(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>
        ) -> Int {
            for vertex in vertices() { labels[vertex] = nil }
            return visitWeakComponents(storingIn: &labels, neighbors: { JoinedSequences(successors(of: $0), predecessors(of: $0)) })
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Labels weak components on a graph that supplies outgoing edges, indexing incoming
        /// neighbors once. Isolated vertices receive their own label and count as one component each.
        @inlinable
        public func labelWeaklyConnectedComponents(storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>) -> Int {
            let incoming = predecessorIndex()
            for vertex in vertices() { labels[vertex] = nil }
            return visitWeakComponents(storingIn: &labels, neighbors: { JoinedSequences(successors(of: $0), incoming[$0, default: []]) })
        }
    }

    extension IncidenceGraph where Self: VertexListGraph {
        /// The initially empty label map doubles as the discovery set. Label on push
        /// so that parallel edges can never put the same vertex on the stack twice.
        @inlinable
        @discardableResult
        func visitWeakComponents<Neighbors: Sequence<VertexDescriptor>>(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>,
            neighbors: (VertexDescriptor) -> Neighbors
        ) -> Int {
            var count = 0
            var pending: [VertexDescriptor] = []
            let cancellation = GraphCancellation(Self.self)
            for root in vertices() {
                guard !cancellation.hasRunOut else { break }
                guard labels[root] == nil else { continue }
                visitWeakComponent(from: root, index: count, storingIn: &labels, pending: &pending, neighbors: neighbors, visit: { _ in })
                count += 1
            }
            return count
        }

        @inlinable
        func visitWeakComponent<Neighbors: Sequence<VertexDescriptor>>(
            from root: VertexDescriptor,
            index: Int,
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>,
            pending: inout [VertexDescriptor],
            neighbors: (VertexDescriptor) -> Neighbors,
            visit: (VertexDescriptor) -> Void
        ) {
            labels[root] = index
            pending.append(root)
            let cancellation = GraphCancellation(Self.self)
            while !cancellation.hasRunOut, let vertex = pending.popLast() {
                visit(vertex)
                // Incoming incidences may already be buffered before a visit cancels.
                guard !cancellation.hasRunOut else { return }
                for neighbor in neighbors(vertex) {
                    guard !cancellation.hasRunOut else { return }
                    guard labels[neighbor] == nil else { continue }
                    labels[neighbor] = index
                    pending.append(neighbor)
                }
            }
        }
    }
#endif
