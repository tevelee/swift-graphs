#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension ComponentQueries where Base: BidirectionalGraph & VertexListGraph {
        /// Labels vertices in the same weakly connected component with the same integer.
        ///
        /// Follows edges in both directions. Labels start at zero in the order components
        /// are encountered in `vertices()`. Replaces any prior label on a graph vertex.
        /// - Returns: The number of components, including isolated vertices.
        /// - Complexity: O(V + E) time with constant-time map access, and O(V) additional space.
        @inlinable
        public func weak(
            storingLabelsIn labels: inout some MutablePropertyMap<Base.VertexDescriptor, Int?>
        ) -> Int {
            graph.visitWeakComponents(roots: Array(graph.vertices()), storingIn: &labels) {
                JoinedSequences(graph.successors(of: $0), graph.predecessors(of: $0))
            }
        }
    }

    extension ComponentQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        /// Labels weak components in vertex order, including isolated vertices.
        /// Union-find reads each outgoing row once and uses O(V) additional space.
        @inlinable
        @_disfavoredOverload
        public func weak(storingLabelsIn labels: inout some MutablePropertyMap<Base.VertexDescriptor, Int?>) -> Int {
            let cancellation = GraphCancellation(Base.self)
            var sets = UnionFindConnectedComponentsRun(on: graph).componentSets(observation: nil)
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
        func visitWeakComponent<Key, Neighbors: Sequence<Key>>(
            from root: Key,
            index: Int,
            storingIn labels: inout some MutablePropertyMap<Key, Int?>,
            pending: inout [Key],
            neighbors: (Key) -> Neighbors,
            visit: (Key) -> Void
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
