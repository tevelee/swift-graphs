#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // Keep out-of-range labels available for cycle checks and later steps of
    // opposite sign. Only representable distances belong in the public map.
    @usableFromInline
    struct RelaxationLabels<Vertex: Hashable, Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline var costs: [Vertex: Cost<Weight>] = [:]
        @usableFromInline var outOfRange: [Vertex: RelaxationDistance<Weight>] = [:]

        @inlinable init() {}

        @inlinable
        func distance(to vertex: Vertex) -> RelaxationDistance<Weight>? {
            if case .finite(let cost) = costs[vertex] { return RelaxationDistance(cost) }
            return outOfRange[vertex]
        }

        @inlinable
        func improvement(from source: Vertex, to destination: Vertex, weight: Weight) -> RelaxationDistance<Weight>? {
            guard let start = distance(to: source), costs[destination] != nil else { return nil }
            let candidate = start.adding(weight)
            if let previous = distance(to: destination), previous <= candidate { return nil }
            return candidate
        }

        @inlinable
        mutating func record(_ distance: RelaxationDistance<Weight>, at vertex: Vertex) {
            costs[vertex] = distance.cost
            if distance.wraps != 0 {
                outOfRange[vertex] = distance
            } else if !outOfRange.isEmpty {
                outOfRange[vertex] = nil
            }
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Relaxes the given starting distances. An edge that still improves its
        /// destination after V − 1 passes witnesses a reachable negative cycle.
        @inlinable
        func relaxDistances<Weight: AdditiveArithmetic & Comparable>(
            _ distances: inout [VertexDescriptor: Cost<Weight>],
            along edges: [(source: VertexDescriptor, edge: EdgeDescriptor, destination: VertexDescriptor)],
            weight: (EdgeDescriptor) -> Weight,
            relaxed: (EdgeDescriptor, VertexDescriptor, Cost<Weight>) -> Void = { _, _, _ in },
            unchanged: (EdgeDescriptor) -> Void = { _ in },
            passCompleted: (Int) -> Void = { _ in }
        ) -> EdgeDescriptor? {
            var labels = RelaxationLabels<VertexDescriptor, Weight>()
            swap(&labels.costs, &distances)
            defer { swap(&labels.costs, &distances) }

            for pass in 0 ..< max(0, vertexCount - 1) {
                var improved = false
                for (source, edge, end) in edges {
                    if let cost = labels.improvement(from: source, to: end, weight: weight(edge)) {
                        labels.record(cost, at: end)
                        relaxed(edge, end, cost.cost)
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
                if labels.improvement(from: source, to: end, weight: weight(edge)) != nil { return edge }
            }
            return nil
        }
    }
#endif
