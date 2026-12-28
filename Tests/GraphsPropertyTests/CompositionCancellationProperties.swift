import Graphs
import Testing

struct CompositionCancellationProperties {
    private enum Input: CaseIterable, Sendable {
        case vertices
        #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
            case transitions, memoizedTransitions
        #endif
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
            #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                func expand<G: IncidenceGraph>(_ base: G) -> [Int] where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
                    let view = base.expanded(initialState: 0) { _, edge in keep(edge.destination) ? edge.destination : nil }
                    let row = view.outgoingEdges(of: view.start(at: 0))
                    if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                    return row.map(\.destination.state)
                }
            #endif
            do {
                try graph.withTaskCancellation { view in
                    switch input {
                        case .vertices:
                            let listing = view.filterVertices(where: keep).vertices()
                            if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                            matches = Array(listing)
                        #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                            case .transitions: matches = expand(view)
                            case .memoizedTransitions: matches = expand(view.memoized())
                        #endif
                    }
                }
                return (calls, matches, false)
            } catch {
                return (calls, matches, error is CancellationError)
            }
        }.value
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension CompositionCancellationProperties {
        // The left factor opts in. A predicate in the ordinary right factor
        // can cancel the task while the product is reading its last degree.
        @Test func strongDegreeDiscardsAnInterruptedFilterCount() async {
            for mask in 0 ..< 16 {
                for stop in 1 ... 5 {
                    let (degree, cancelled) = await Task {
                        let left = InlineGraph(edges: [(0, 1), (0, 2)])
                        let star = InlineGraph(edges: (0 ..< 4).map { (0, $0) })
                        var calls = 0
                        let right = star.filterEdges { edge in
                            calls += 1
                            if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                            return mask & (1 << edge.destination) != 0
                        }
                        var result = -1
                        do {
                            try left.withTaskCancellation { view in
                                result = view.products(with: right).strong().outDegree(of: .init(0, 0))
                            }
                            return (result, false)
                        } catch {
                            return (result, error is CancellationError)
                        }
                    }.value
                    let expected = stop <= 4 ? 0 : 2 + 3 * mask.nonzeroBitCount
                    if degree != expected || cancelled != (stop <= 4) {
                        Issue.record("Mask \(mask), stop \(stop), degree \(degree), expected \(expected), cancelled \(cancelled)")
                        return
                    }
                }
            }
        }
    }
#endif

extension CompositionCancellationProperties {
    @Test func undirectedDegreesKeepOnlyCompleteCounts() async {
        // The loop occurs in both directions. Each of the other edges
        // contributes once, including the reciprocal pair.
        for mask in 0 ..< 16 {
            let expected = mask.nonzeroBitCount + (mask & 1)
            for stop in 1 ... 6 {
                let (degree, calls, cancelled) = await Task {
                    let graph = InlineGraph(edges: [(0, 0), (0, 1), (1, 0), (2, 0)]).indexingIncomingEdges()
                    var calls = 0
                    var result = -1
                    do {
                        try graph.withTaskCancellation { view in
                            let filtered = view.filterEdges { edge in
                                calls += 1
                                if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                                let bit = edge.source == 0 ? edge.destination : edge.source + 1
                                return mask & (1 << bit) != 0
                            }
                            result = filtered.undirected().outDegree(of: 0)
                        }
                        return (result, calls, false)
                    } catch {
                        return (result, calls, error is CancellationError)
                    }
                }.value
                if degree != (stop <= 5 ? 0 : expected) || calls != min(stop, 5) || cancelled != (stop <= 5) {
                    Issue.record("Mask \(mask), stop \(stop), degree \(degree), calls \(calls), cancelled \(cancelled)")
                    return
                }
            }
        }
    }
}
