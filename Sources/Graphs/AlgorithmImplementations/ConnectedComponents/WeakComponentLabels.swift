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
            labelWeaklyConnectedComponents(storingIn: &labels, predecessors: predecessors(of:))
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Labels weak components on a graph that supplies outgoing edges, indexing incoming
        /// neighbors once. Isolated vertices receive their own label and count as one component each.
        @inlinable
        public func labelWeaklyConnectedComponents(storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>) -> Int {
            let incoming = predecessorIndex()
            return labelWeaklyConnectedComponents(storingIn: &labels, predecessors: { incoming[$0] ?? [] })
        }
    }

    extension IncidenceGraph where Self: VertexListGraph {
        @inlinable
        func labelWeaklyConnectedComponents<Incoming: Sequence<VertexDescriptor>>(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>,
            predecessors: (VertexDescriptor) -> Incoming
        ) -> Int {
            for vertex in vertices() { labels[vertex] = nil }
            var count = 0
            var pending: [VertexDescriptor] = []
            for root in vertices() where labels[root] == nil {
                labels[root] = count
                pending.append(root)
                while let vertex = pending.popLast() {
                    for neighbor in successors(of: vertex) where labels[neighbor] == nil {
                        labels[neighbor] = count
                        pending.append(neighbor)
                    }
                    for neighbor in predecessors(vertex) where labels[neighbor] == nil {
                        labels[neighbor] = count
                        pending.append(neighbor)
                    }
                }
                count += 1
            }
            return count
        }
    }
#endif
