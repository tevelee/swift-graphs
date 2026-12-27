extension ShortestPathsWithAllPredecessors {
    // Walk backward with one frame per vertex on the current simple path.
    // Each completed prefix contributes once per occurrence of its incoming edge.
    func countPaths<Count: Numeric>(
        to destination: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>,
        adding: (Count, Count) -> Count?
    ) -> Count? {
        let cancellation = GraphCancellation(type(of: graph))
        guard !cancellation.hasRunOut else { return nil }
        var totals: [Vertex: Count] = [source: 1]
        var active: [Vertex: Int] = [:]
        var stack: [CountFrame<Vertex, Edge, Count>] = []

        func descend(to vertex: Vertex) -> Bool {
            guard !cancellation.hasRunOut, let edges = predecessors[vertex], !cancellation.hasRunOut else { return false }
            active[vertex] = stack.count
            stack.append(CountFrame(vertex: vertex, incoming: edges.makeIterator()))
            return true
        }

        guard descend(to: destination) else { return nil }
        while !cancellation.hasRunOut {
            let index = stack.count - 1
            let contribution: Count
            if let edge = stack[index].incoming.next() {
                guard let parent = graph.predecessorSource(of: edge, endingAt: stack[index].vertex, cancellation: cancellation) else { return nil }
                if let depth = active[parent] {
                    stack[index].earliestReturn = min(stack[index].earliestReturn, depth)
                    continue
                }
                guard !cancellation.hasRunOut else { return nil }
                guard let saved = totals[parent] else {
                    guard descend(to: parent) else { return nil }
                    continue
                }
                contribution = saved
            } else {
                let frame = stack.removeLast()
                if stack.isEmpty { return frame.count }
                active[frame.vertex] = nil
                guard !cancellation.hasRunOut else { return nil }
                // A route back to this frame or an ancestor makes its count
                // depend on the current branch. Cycles entirely below the
                // frame do not prevent sharing its completed total.
                if frame.earliestReturn > index { totals[frame.vertex] = frame.count }
                stack[index - 1].earliestReturn = min(stack[index - 1].earliestReturn, frame.earliestReturn)
                contribution = frame.count
            }
            let top = stack.count - 1
            guard !cancellation.hasRunOut, let total = adding(stack[top].count, contribution) else { return nil }
            stack[top].count = total
        }
        return nil
    }
}

private struct CountFrame<Vertex, Edge, Count: Numeric> {
    let vertex: Vertex
    var incoming: IndexingIterator<[Edge]>
    var earliestReturn = Int.max
    var count: Count = .zero
}
