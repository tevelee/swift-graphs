import VerificationEngine
import VerificationModel

func checkEulerian(_ input: Input, undirected: Bool, _ report: EulerianReport) throws {
    let graph = undirected ? input.withFlippedIncidences : input
    // Isolated vertices only matter when there are no edges. A loop contributes
    // two to undirected degree and contributes zero to directed imbalance.
    var degrees = Array(repeating: 0, count: input.count)
    var active: Set<Int> = []
    for edge in input.edges {
        active.insert(edge.source)
        active.insert(edge.target)
        degrees[edge.source] += 1
        degrees[edge.target] += undirected ? 1 : -1
    }
    let connected = !input.vertices.isEmpty && input.components().filter { !active.isDisjoint(with: $0) }.count <= 1
    let unpaired = undirected ? degrees.filter { $0 % 2 == 1 } : degrees.filter { $0 != 0 }
    let cycle = connected && unpaired.isEmpty
    let path = cycle || (connected && (undirected ? unpaired.count == 2 : unpaired.sorted() == [-1, 1]))
    for (name, value) in [("hasPath", report.hasPath), ("bfsPath", report.bfsPath), ("dfsPath", report.dfsPath)] {
        try require(value == path, "incorrect Eulerian \(name) decision", path, value)
    }
    for (name, value) in [("hasCycle", report.hasCycle), ("bfsCycle", report.bfsCycle), ("dfsCycle", report.dfsCycle)] {
        try require(value == cycle, "incorrect Eulerian \(name) decision", cycle, value)
    }
    func check(_ route: Route?, _ name: String, exists: Bool, closed: Bool) throws {
        try require((route != nil) == exists, "incorrect Eulerian \(name) existence", exists, route != nil)
        guard let route else { return }
        try require(input.vertices.contains(route.source), "invalid Eulerian start", Array(input.vertices), route.source)
        _ = try routeCost(graph, route, from: route.source, to: closed ? route.source : route.destination)
        // Only fold flipped IDs after checking their direction and bounds.
        let original = route.edges.map { $0 < input.edges.count ? $0 : $0 - input.edges.count }
        let expected = Array(input.edges.indices)
        try require(original.sorted() == expected, "trail must use each original edge once", expected, original)
    }
    try check(report.path, "path", exists: path, closed: false)
    try check(report.cycle, "cycle", exists: cycle, closed: true)
    try require(report.rereads.isEmpty, "Eulerian query reopened a single-pass input", [] as [String], report.rereads)
}
