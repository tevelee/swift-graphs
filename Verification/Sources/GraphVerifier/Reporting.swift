import Foundation
import VerificationModel

struct Origin: Codable {
    let origin: String
    let seed: UInt64?
    let vertices, edges, probes: Int
    let reduction: String
}

struct Comparison: Codable {
    let operation, outcome: String
    let output, expected, actual: JSON?
}

struct Location: Codable {
    let file: String
    let line: Int
    let note: String
    var description: String { "\(file):\(line)" }
}

struct Finding: Codable {
    var version = 1
    let operation: String
    let input: Input
    let rule: String
    let expected, actual: JSON
    let witness: [String: JSON]
    let pair: [Int]?
    let checker: String?
    let inspect, probe: Location?
    let comparisons: [Comparison]
    var origins: [Origin]
    let output: JSON?

    var query: String {
        let family = operation.prefix { $0 != "/" }
        let endpoints: String
        if let goals = input.goals, let source = input.source {
            endpoints = "from \(source) to any of \(goals)" + (pair?.last.map { ", returned goal \($0)" } ?? "")
        } else if let sources = input.sources {
            endpoints = "from sources \(sources)"
        } else if let pair {
            endpoints = pair.map(String.init).joined(separator: " → ") + (allPairs.contains(operation) ? " (all-pairs result)" : "")
        } else if allPairs.contains(operation) {
            endpoints = "all ordered pairs"
        } else if ["flow", "paths", "path"].contains(family) || operation == "distance/bfsFiltered", let s = input.source, let t = input.target {
            endpoints = "\(s) → \(t)"
        } else if let s = input.source {
            endpoints = "from \(s)"
        } else {
            endpoints = "whole graph"
        }
        switch operation {
            case "paths/yen": return "\(endpoints), k = \(input.parameter)"
            case "search/depthLimited", "search/iterativelyDeepening", "traversal/multiSourceDepthLimited":
                return "\(endpoints), maximum depth \(input.parameter)"
            case "search/bfsFiltered", "search/dfsFiltered": return "\(endpoints), edge weight ≤ \(input.parameter)"
            case "distance/bfsFiltered": return "\(endpoints), destination rank ≤ \(input.parameter)"
            case "flow/minCost": return endpoints + (input.parameter == 4 ? ", maximum flow" : ", demand \(input.parameter)")
            default: return endpoints
        }
    }
}

struct Row: Codable {
    let operation: String
    var replays = 0, generated = 0
    var failed = false
}

private func peerOperations(_ op: String, _ pair: [Int]?) -> [String] {
    if multiGoal.contains(op) { return op == "path/astarUntilAny" ? ["path/dijkstraUntilAny"] : [] }
    if op == "search/astar" { return ["search/dijkstra", "search/uniformCost"] }
    let groups = [
        ["color/greedy", "color/dsatur", "color/welshPowell"], ["components/dfs", "components/unionFind", "components/weakLabels"],
        ["components/kosaraju", "components/tarjan"], ["topology/dfs", "topology/kahn"], ["forest/prim", "forest/kruskal", "forest/boruvka"],
        ["flow/dinic", "flow/edmondsKarp", "flow/fordFulkerson"], ["orbit/firstVisit", "orbit/floyd"],
        ["isomorphism/vf2", "isomorphism/weisfeilerLehman", "isomorphism/enhanced"],
        ["distance/weighted", "distance/csr", "distance/coo", "distance/dial"], ["distance/bellmanFord", "distance/spfa"],
        ["distance/floydWarshall", "distance/johnson"], ["distance/negativeCycleSPFA", "distance/negativeCycleBellmanFord"],
        ["search/dijkstra", "search/uniformCost"],
    ]
    let peers = op.hasPrefix("path/") && pair?.count == 2 ? ["path/dijkstra", "path/astar", "path/bidirectional"] : groups.first { $0.contains(op) } ?? []
    return Array(peers.filter { $0 != op }.prefix(2))
}

private func locate(_ path: String, _ anchor: String, _ note: String, root: URL) -> Location? {
    guard let contents = try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8),
        let line = contents.components(separatedBy: "\n").firstIndex(where: { $0.contains(anchor) })
    else { return nil }
    return Location(file: path, line: line + 1, note: note)
}

private func implementation(_ op: String, _ issue: Issue, root: URL) -> Location? {
    let spec: (String, String, String)
    switch (op, issue.rule) {
        case ("path/astarAdmissible", "path costs differ"), ("path/astarUntilAny", "path costs differ"):
            spec = ("ShortestPath/AStar", "labels.record(newCost, at: neighbor", "Inspect whether the improved estimate reopens a previously expanded vertex.")
        case ("color/dsatur", "improper coloring"):
            spec = ("Coloring/DSaturColoring", "let neighbors = adjacency[nextVertex]", "Inspect the conflicting endpoints during color selection.")
        case ("color/welshPowell", "improper coloring"):
            spec = ("Coloring/WelshPowellColoring", "let neighbors = adjacency[otherVertex]", "Inspect the neighbors used to build this color class.")
        case ("communities/louvain", "reported modularity differs from the partition"):
            spec = (
                "CommunityDetection/LouvainCommunityDetection", "modularity = (Double(internalArcs)", "Compare the internal edge count and community volumes."
            )
        case ("ordering/smallestLast", "did not remove a minimum-degree vertex"):
            spec = ("VertexOrdering/SmallestLastVertexOrdering", "func removeIncidence", "Inspect degree updates preceding the observed removal.")
        case ("path/bidirectional", "wrong vertex endpoints"):
            spec = ("ShortestPath/BidirectionalDijkstra", "while let optionalEdge = forwardPredecessors", "Inspect endpoint reconstruction on both halves.")
        case ("path/hierarchy", "incorrect distance"):
            spec = ("ShortestPath/ContractionHierarchyQuery", "public func shortestDistance(", "Trace the upward search on this ordered pair.")
        case ("path/hierarchy", "path costs differ"):
            spec = (
                "ShortestPath/ContractionHierarchyPreprocessing", "func cheapestOriginalEdge(",
                "Compare original edge identities and costs during shortcut unpacking."
            )
        case ("properties/bipartite", "incorrect bipartite decision"):
            spec = (
                "GraphProperties/Bipartite/DFSBipartitePropertyAlgorithm", "else if color[neighbor] == currentColor",
                "Inspect the coloring conflict in the bipartite traversal."
            )
        default: return nil
    }
    return locate("Sources/Graphs/AlgorithmImplementations/" + spec.0 + ".swift", spec.1, spec.2, root: root)
}

struct Report {
    let root: URL
    var probeOverride: URL?
    var findings: [Finding] = []
    var reductions = 0

    mutating func record(_ op: String, _ input: Input, _ failure: Observation, origin: String, seed: UInt64?, evaluate: Evaluate) throws -> Reduction {
        let reduced = try reduce(op, input, failure, evaluate: evaluate)
        let g = reduced.input
        let issue = reduced.observation.issue!
        reductions += reduced.probes
        let source = Origin(origin: origin, seed: seed, vertices: input.count, edges: input.edges.count, probes: reduced.probes, reduction: reduced.status)
        if let i = findings.firstIndex(where: { $0.operation == op && $0.input == g && $0.rule == issue.rule && $0.actual == issue.actual }) {
            findings[i].origins.append(source)
            return reduced
        }
        var comparisonInput = g
        if op.hasPrefix("path/"), !multiGoal.contains(op), let pair = issue.pair, pair.count == 2 {
            comparisonInput.source = pair[0]
            comparisonInput.target = pair[1]
        }
        let comparisons = try (issue.process ? [] : peerOperations(op, issue.pair)).map { peer in
            let observed = try evaluate(peer, comparisonInput)
            return Comparison(
                operation: peer,
                outcome: observed.issue?.rule ?? "passed its contract",
                output: observed.output,
                expected: observed.issue?.expected,
                actual: observed.issue?.actual
            )
        }
        let parts = op.components(separatedBy: "/")
        let anchor = "(\"\(parts[0])\", \"\(parts[1])\")"
        let probe = ["Paths", "Search", "Networks", "Analysis"].compactMap {
            locate("Verification/Sources/GraphProbe/\($0).swift", anchor, "Swift probe call", root: root)
        }.first
        findings.append(
            Finding(
                operation: op,
                input: g,
                rule: issue.rule,
                expected: issue.expected,
                actual: issue.actual,
                witness: issue.witness,
                pair: issue.pair,
                checker: issue.checker,
                inspect: implementation(op, issue, root: root),
                probe: probe,
                comparisons: comparisons,
                origins: [source],
                output: reduced.observation.output
            )
        )
        print("FAIL \(op) · \(issue.rule) · expected \(issue.expected.text) · actual \(issue.actual.text)")
        return reduced
    }

    func write(_ directory: URL, seed: UInt64?, rows: [Row], environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        struct Document: Encodable {
            let revision, timestamp: String
            let seed: UInt64?
            let environment: [String: String]
            let operations: [Row]
            let findings: [Finding]
        }
        func metadata(_ args: [String]) -> String? {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = args
            process.currentDirectoryURL = root
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) : nil
        }
        let fm = FileManager.default
        let env = environment
        let detail = directory.appendingPathComponent("report")
        try fm.createDirectory(at: detail, withIntermediateDirectories: true)
        var rev = metadata(["git", "rev-parse", "HEAD"]) ?? "unavailable"
        if let dirty = metadata(["git", "status", "--porcelain", "--", "Sources", "Package*.swift"]), !dirty.isEmpty { rev += " (local library changes)" }
        let swift = metadata(["swift", "--version"])?.components(separatedBy: "\n").first ?? "unavailable"
        let date = ISO8601DateFormatter().string(from: Date())
        let sorted = findings.sorted { ($0.operation, $0.rule) < ($1.operation, $1.rule) }
        var toolchain = ["swift": swift]
        if let probeOverride { toolchain["externalProbe"] = probeOverride.path }
        let doc = Document(revision: rev, timestamp: date, seed: seed, environment: toolchain, operations: rows, findings: sorted)
        try encoded(doc, pretty: true).write(to: detail.appendingPathComponent("findings.json"), options: .atomic)
        func sourceLink(_ path: String) -> String {
            let parts = path.split(separator: ":")
            guard parts.count == 2 else { return path }
            if let server = env["GITHUB_SERVER_URL"], let repo = env["GITHUB_REPOSITORY"], let sha = env["GITHUB_SHA"] {
                return "[\(path)](\(server)/\(repo)/blob/\(sha)/\(parts[0])#L\(parts[1]))"
            }
            var base = directory.standardizedFileURL.pathComponents
            var dest = root.appendingPathComponent(String(parts[0])).standardizedFileURL.pathComponents
            while let first = base.first, dest.first == first {
                base.removeFirst()
                dest.removeFirst()
            }
            let relative = (Array(repeating: "..", count: base.count) + dest).joined(separator: "/")
            return "[\(path)](<\(relative)>)"
        }
        let failed = rows.filter(\.failed).count
        let totals = "\(rows.reduce(0){$0+$1.replays}) corpus replays · \(rows.reduce(0){$0+$1.generated}) generated inputs · \(reductions) reduction probes"
        var lines = [
            "# Algorithm verification", "", "\(failed) of \(rows.count) operations failed. \(sorted.count) distinct failing examples.", "",
            totals + (seed.map { " · generation seed `\($0)`." } ?? "."), "",
            (probeOverride == nil ? "Library revision" : "Verifier checkout") + " `\(rev)`. \(swift). Reported \(date).",
        ]
        if let probeOverride { lines += ["", "External probe `\(probeOverride.path)`."] }
        for f in sorted {
            let g = f.input
            let edges = g.edges.enumerated().map { id, e in "#\(id) \(e.source) → \(e.target) (weight \(e.weight), capacity \(e.capacity))" }
            lines += [
                "", "## \(f.operation) — \(f.rule)", "",
                "Vertices `\(Array(g.vertices))`. Edges in insertion order · " + (edges.isEmpty ? "none" : edges.joined(separator: ", ")), "",
                "Query · \(f.query)",
                "", "| Expected | Actual |", "|---|---|", "| `\(f.expected.text)` | `\(f.actual.text)` |", "",
            ]
            if f.operation == "path/hierarchy" { lines.append("- Contraction ranks by vertex · `\(g.order)`") }
            if let h = g.heuristic { lines.append("- Heuristic estimates by vertex · `\(h)`") }
            if let grid = g.grid { lines.append("- Grid width \(grid.width), row-major cell IDs by vertex · `\(grid.cells)`") }
            if f.operation == "traversal/bestFirst" || f.operation == "distance/bfsFiltered" { lines.append("- Ranks by vertex · `\(g.order)`") }
            for (key, value) in f.witness.sorted(by: { $0.key < $1.key }) { lines.append("- \(key) · `\(value.text)`") }
            for peer in f.comparisons { lines.append("- Same query with `\(peer.operation)` · \(peer.outcome)") }
            if let checker = f.checker { lines.append("- Failing check · " + sourceLink(checker)) }
            if let location = f.inspect ?? f.probe { lines.append("- \(location.note) " + sourceLink(location.description)) }
            for source in f.origins { lines.append("- From `\(source.origin)` (V=\(source.vertices), E=\(source.edges)) · \(source.reduction)") }
            let replay = String(decoding: try encoded(Record(operation: f.operation, input: g)), as: UTF8.self)
            let probeArgument = probeOverride.map { " --probe '" + $0.path.replacingOccurrences(of: "'", with: "'\\''") + "'" } ?? ""
            lines += ["", "Replay from the repository root.", "", "```sh", "Verification/run\(probeArgument) --replay - <<'JSON'", replay, "JSON", "```"]
        }
        lines += ["", "## Operations", "", "| Operation | Replays | Generated | Outcome |", "|---|---:|---:|---|"]
        for r in rows { lines.append("| `\(r.operation)` | \(r.replays) | \(r.generated) | \(r.failed ? "failed" : "passed") |") }
        let markdown = lines.joined(separator: "\n") + "\n"
        try Data(markdown.utf8).write(to: directory.appendingPathComponent("summary.md"), options: .atomic)
        if let path = env["GITHUB_STEP_SUMMARY"] {
            if !fm.fileExists(atPath: path) { fm.createFile(atPath: path, contents: nil) }
            let handle = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data((markdown.utf8.count < 980000 ? markdown : "\(totals). Full report in the graph-verification artifact.\n").utf8))
        }
        print("Report \(directory.appendingPathComponent("summary.md").path)")
    }
}
