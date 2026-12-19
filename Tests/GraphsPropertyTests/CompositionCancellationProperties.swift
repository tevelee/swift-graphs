import Graphs
import Testing

struct CompositionCancellationProperties {
    private enum Input: CaseIterable, Sendable {
        case vertices, transitions, memoizedTransitions
    }

    /// The vertex listing and the outgoing row of 0 both enumerate 0 through 3.
    /// A callback that cancels counts as a call but cannot publish its match.
    @Test func interruptedViewsReturnOnlyCompletedMatches() async {
        let vertices = Array(0 ..< 4)
        for mask in 0 ..< (1 << vertices.count) {
            for limit in 0 ... vertices.count + 1 {
                let calls = Array(vertices.prefix(limit))
                let matches = vertices.prefix(max(0, limit - 1)).filter { mask & (1 << $0) != 0 }
                for input in Input.allCases {
                    let result = await read(vertices, input: input, mask: mask, limit: limit)
                    if result.calls != calls || result.matches != matches || result.cancelled != (limit <= vertices.count) {
                        Issue.record("Input \(input), mask \(mask), limit \(limit), expected calls \(calls), matches \(matches), got \(result)")
                        return
                    }
                }
            }
        }
    }

    private func read(
        _ vertices: [Int],
        input: Input,
        mask: Int,
        limit: Int
    ) async -> (calls: [Int], matches: [Int], cancelled: Bool) {
        await Task {
            let graph = InlineGraph(edges: vertices.map { (0, $0) })
            var calls: [Int] = []
            var matches: [Int] = []
            func keep(_ vertex: Int) -> Bool {
                calls.append(vertex)
                if calls.count == limit { withUnsafeCurrentTask { $0?.cancel() } }
                return mask & (1 << vertex) != 0
            }
            func expand<G: IncidenceGraph>(_ base: G) -> [Int] where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
                let view = base.expanded(initialState: 0) { _, edge in keep(edge.destination) ? edge.destination : nil }
                let row = view.outgoingEdges(of: view.start(at: 0))
                if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                return row.map(\.destination.state)
            }
            do {
                try graph.withTaskCancellation { view in
                    switch input {
                        case .vertices:
                            let listing = view.filterVertices(where: keep).vertices()
                            if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                            matches = Array(listing)
                        case .transitions: matches = expand(view)
                        case .memoizedTransitions: matches = expand(view.memoized())
                    }
                }
                return (calls, matches, false)
            } catch {
                return (calls, matches, error is CancellationError)
            }
        }.value
    }
}
