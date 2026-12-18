import VerificationEngine
import VerificationModel

func checkStrongComponentTrace(_ g: Input, _ output: JSON) throws {
    let trace = try output.decode(StrongComponentTrace.self)
    try require(trace.rereads.isEmpty, "reopened a single-pass sequence", [] as [String], trace.rereads)
    let expected = sortedGroups(g.components(strong: true))
    for (name, run) in [("tarjan", trace.tarjan), ("stream", trace.stream), ("kosaraju", trace.kosaraju)] {
        try g.partition(run.groups)
        try require(sortedGroups(run.groups) == expected, "\(name) violates mutual reachability", expected, run.groups)
        try require(run.events == run.groups, "\(name) completion events disagree with results", run.groups, run.events)
    }

    let stream = trace.stream.groups
    try require(trace.tarjan.groups == stream, "stream differs from eager Tarjan", trace.tarjan.groups, stream)
    let counts = Array(0 ... stream.count)
    try require(trace.eventCounts == counts, "expected one completion per request", counts, trace.eventCounts)

    // Only edges between distinct groups constrain reverse topological order.
    var index = Array(repeating: 0, count: g.count)
    for (offset, group) in stream.enumerated() {
        for v in group { index[v] = offset }
    }
    for edge in g.edges where index[edge.source] < index[edge.target] {
        try require(false, "stream emitted a source before its successor", "sink first", stream, pair: [edge.source, edge.target])
    }
}
