import Graphs

extension TopologicallyOrderedGraph where VertexDescriptor: Hashable {
    // All incoming contributions are final when the vertex is processed.
    func propagated<T>(initial: (VertexDescriptor) -> T, along extend: (T, EdgeDescriptor) -> T, combining merge: (T, T) -> T) -> [VertexDescriptor: T] {
        let order = topologicalOrder
        var labels = Dictionary(uniqueKeysWithValues: order.map { ($0, initial($0)) })
        for u in order {
            let current = labels[u]!
            for e in outgoingEdges(of: u) {
                guard let v = destination(of: e) else { continue }
                labels.updateValue(merge(labels[v]!, extend(current, e)), forKey: v)
            }
        }
        return labels
    }

    // Small exact counts and costs only.
    func pathCounts(from source: VertexDescriptor) -> [VertexDescriptor: Int] {
        propagated(initial: { $0 == source ? 1 : 0 }, along: { value, _ in value }, combining: +)
    }

    func longestDistances(from source: VertexDescriptor, weight: CostDefinition<Self, Int>) -> [VertexDescriptor: Int] {
        distances(from: source, weight: weight, choosing: max)
    }

    func shortestDistances(from source: VertexDescriptor, weight: CostDefinition<Self, Int>) -> [VertexDescriptor: Int] {
        distances(from: source, weight: weight, choosing: min)
    }

    private func distances(from source: VertexDescriptor, weight: CostDefinition<Self, Int>, choosing choose: (Int, Int) -> Int) -> [VertexDescriptor: Int] {
        let result: [VertexDescriptor: Int?] = propagated(
            initial: { $0 == source ? 0 : nil },
            along: { value, e in value.map { $0 + weight.costToExplore(e, self) } },
            combining: { a, b in
                guard let a, let b else { return a ?? b }
                return choose(a, b)
            }
        )
        return result.compactMapValues { $0 }
    }
}
