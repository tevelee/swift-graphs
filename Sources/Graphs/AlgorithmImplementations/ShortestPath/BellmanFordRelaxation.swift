#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Relaxes the given starting distances. An edge that still improves its
        /// destination after V − 1 passes witnesses a reachable negative cycle.
        @inlinable
        func relaxDistances<Weight: AdditiveArithmetic & Comparable>(
            _ distances: inout [VertexDescriptor: Cost<Weight>],
            along edges: [(source: VertexDescriptor, edge: EdgeDescriptor, destination: VertexDescriptor)],
            weight: (EdgeDescriptor) -> Weight,
            relaxed: (EdgeDescriptor, VertexDescriptor, Weight) -> Void = { _, _, _ in },
            unchanged: (EdgeDescriptor) -> Void = { _ in },
            passCompleted: (Int) -> Void = { _ in }
        ) -> EdgeDescriptor? {
            func improvement(from source: VertexDescriptor, across edge: EdgeDescriptor, to destination: VertexDescriptor) -> Weight? {
                let edgeWeight = weight(edge)
                guard case .finite(let start) = distances[source], let previous = distances[destination] else { return nil }
                guard case .finite(let candidate) = Cost.finite(start).addingPathWeight(edgeWeight) else { return nil }
                return .finite(candidate) < previous ? candidate : nil
            }

            for pass in 0 ..< max(0, vertexCount - 1) {
                var improved = false
                for (source, edge, end) in edges {
                    if let cost = improvement(from: source, across: edge, to: end) {
                        distances[end] = .finite(cost)
                        relaxed(edge, end, cost)
                        improved = true
                    } else {
                        unchanged(edge)
                    }
                }
                passCompleted(pass)
                if !improved { break }
                // Distances that could still improve do not witness a cycle here.
                if hasRunOut { return nil }
            }

            for (source, edge, end) in edges {
                if improvement(from: source, across: edge, to: end) != nil { return edge }
            }
            return nil
        }
    }
#endif
