import Graphs
import VerificationModel

extension Fixture {
    func strongComponentTrace() -> StrongComponentTrace {
        // Each traversal owns independent cursors over the same vertices and rows.
        let queries = directedWalks
        var trace = StrongComponentTrace()
        queries.query("tarjan") { graph in
            let result = graph.stronglyConnectedComponents(
                using: .tarjan().observing { if case .componentFinished(let group) = $0 { trace.tarjan.events.append(group) } }
            )
            trace.tarjan.groups = result.components
        }
        queries.query("kosaraju") { graph in
            let result = graph.stronglyConnectedComponents(
                using: .kosaraju().observing { if case .componentFinished(let group) = $0 { trace.kosaraju.events.append(group) } }
            )
            trace.kosaraju.groups = result.components
        }
        queries.query("stream") { graph in
            let stream = graph.stronglyConnectedComponentSequence().observing {
                if case .componentFinished(let group) = $0 { trace.stream.events.append(group) }
            }
            let iterator = stream.makeIterator()
            trace.eventCounts.append(trace.stream.events.count)
            while let group = iterator.next() {
                trace.stream.groups.append(group)
                trace.eventCounts.append(trace.stream.events.count)
            }
        }
        trace.rereads = queries.rereads
        return trace
    }
}
