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
            visitWeakComponents(roots: Array(vertices()), storingIn: &labels) {
                JoinedSequences(successors(of: $0), predecessors(of: $0))
            }
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Labels weak components in vertex order, including isolated vertices.
        /// Union-find reads each outgoing row once and uses O(V) additional space.
        @inlinable
        public func labelWeaklyConnectedComponents(storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>) -> Int {
            let cancellation = GraphCancellation(Self.self)
            var sets = UnionFindConnectedComponents(on: self).componentSets(observation: nil)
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
        func visitWeakComponents<Neighbors: Sequence<VertexDescriptor>>(
            roots: [VertexDescriptor],
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>,
            neighbors: (VertexDescriptor) -> Neighbors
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
                visitWeakComponent(from: root, index: count, storingIn: &labels, pending: &pending, neighbors: neighbors, visit: { _ in })
                count += 1
            }
            return cancellation.hasRunOut ? 0 : count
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
                    guard !cancellation.hasRunOut else { return }
                    labels[neighbor] = index
                    pending.append(neighbor)
                }
            }
        }
    }
#endif
