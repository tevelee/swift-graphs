import Foundation
import VerificationEngine
import VerificationModel

private func query(_ operation: GraphOperation, _ input: Input, _ pair: [Int]?) -> String {
    let family = operation.family
    let endpoints: String
    if let goals = input.goals, let source = input.source {
        endpoints = "from \(source) to any of \(goals)" + (pair?.last.map { ", returned goal \($0)" } ?? "")
    } else if let sources = input.sources {
        endpoints = "from sources \(sources)"
    } else if let pair {
        endpoints = pair.map(String.init).joined(separator: " → ") + (operation.profile.query == .allPairs ? " (all-pairs result)" : "")
    } else if operation.profile.query == .allPairs {
        endpoints = "all ordered pairs"
    } else if ["flow", "paths", "path"].contains(family) || operation.id == "distance/bfsFiltered", let s = input.source, let t = input.target {
        endpoints = "\(s) → \(t)"
    } else if let s = input.source {
        endpoints = "from \(s)"
    } else {
        endpoints = "whole graph"
    }
    switch operation.id {
        case "paths/yen": return "\(endpoints), k = \(input.parameter)"
        case "search/depthLimited", "search/iterativelyDeepening", "traversal/multiSourceDepthLimited":
            return "\(endpoints), maximum depth \(input.parameter)"
        case "search/bfsFiltered", "search/dfsFiltered": return "\(endpoints), edge weight ≤ \(input.parameter)"
        case "distance/bfsFiltered": return "\(endpoints), destination rank ≤ \(input.parameter)"
        case "flow/minCost": return endpoints + (input.parameter == 4 ? ", maximum flow" : ", demand \(input.parameter)")
        default: return endpoints
    }
}

private func peerOperations(_ operation: GraphOperation, _ pair: [Int]?) -> [String] {
    let op = operation.id
    if operation.profile.query == .multiGoal { return op == "path/astarUntilAny" ? ["path/dijkstraUntilAny"] : [] }
    if op == "topology/priority" { return ["topology/kahn", "topology/dfs"] }
    if op == "search/astar" { return ["search/dijkstra", "search/uniformCost"] }
    let groups = [
        ["color/greedy", "color/dsatur", "color/welshPowell"], ["components/dfs", "components/unionFind", "components/weakLabels", "components/dfsDirected"],
        ["properties/bipartite", "properties/bipartiteBFSDirected", "properties/bipartiteDFSDirected"],
        ["condensation/default", "condensation/tarjan", "condensation/kosaraju"],
        ["components/kosaraju", "components/tarjan"], ["topology/dfs", "topology/kahn"], ["forest/prim", "forest/kruskal", "forest/boruvka"],
        ["flow/dinic", "flow/edmondsKarp", "flow/fordFulkerson"], ["orbit/firstVisit", "orbit/floyd"],
        ["isomorphism/vf2", "isomorphism/weisfeilerLehman", "isomorphism/enhanced"],
        ["distance/weighted", "distance/csr", "distance/coo", "distance/dial"], ["distance/bellmanFord", "distance/spfa"],
        ["path/savedBellmanFord", "path/savedSPFA"], ["distance/floydWarshall", "distance/johnson"],
        ["distance/negativeCycleSPFA", "distance/negativeCycleBellmanFord"],
        ["search/dijkstra", "search/uniformCost"],
    ]
    let peers = operation.family == "path" && pair?.count == 2 ? ["path/dijkstra", "path/astar", "path/bidirectional"] : groups.first { $0.contains(op) } ?? []
    return Array(peers.filter { $0 != op }.prefix(2))
}

func locate(_ path: String, _ anchor: String, _ note: String, root: URL) -> Location? {
    guard let contents = try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8),
        let line = contents.components(separatedBy: "\n").firstIndex(where: { $0.contains(anchor) })
    else { return nil }
    return Location(file: path, line: line + 1, note: note)
}

private func probeCall(_ file: String, _ anchor: String, root: URL) -> Location? {
    locate("Verification/Sources/GraphProbe/\(file).swift", anchor, "Swift probe call", root: root)
}

func probeCase(_ file: String, _ name: String, root: URL) -> Location? {
    probeCall(file, "case .\(name):", root: root)
}

private func implementation(_ operation: GraphOperation, _ issue: Issue, root: URL) -> Location? {
    if issue.rule == "wrong reconstructed generations" {
        return locate(
            "Sources/Graphs/AlgorithmDefinitions/TopologicalGenerations.swift",
            "generation[successor] =",
            "Follow the generation updates for an order without a saved plan.",
            root: root
        )
    }
    if issue.rule == "saved path accepted a different source" {
        return locate(
            "Sources/Graphs/AlgorithmDefinitions/SingleSourceShortestPath.swift",
            "if let savedSource = self.source",
            "Check the requested source before following predecessor edges.",
            root: root
        )
    }
    let op = operation.id
    let spec: (String, String, String)
    switch (op, issue.rule) {
        case ("path/astarAdmissible", "path costs differ"), ("path/astarUntilAny", "path costs differ"):
            spec = (
                "ShortestPath/AStarVisits", "enqueue(neighbor, at: .finite(newCost))",
                "Inspect whether the improved estimate reopens a previously expanded vertex."
            )
        case ("topology/dfs", _):
            spec = ("TopologicalSort/DepthFirstTopologicalSort", "var forest =", "Check the finish order, tree parents and cross edges.")
        case ("topology/priority", "wrong ready order"), ("topology/priority", "wrong adjacency list ready order"):
            spec = ("TopologicalSort/Kahn", "mutating func prioritized", "Check release order when multiple ready vertices have equal priority.")
        case ("topology/kahn", _), ("topology/priority", _):
            spec = ("TopologicalSort/Kahn", "var state = Generations", "Follow the initial scan and the release of each ready vertex.")
        case ("color/dsatur", "improper coloring"):
            spec = ("Coloring/DSatur", "for neighbor in adjacency[vertex,", "Inspect the conflicting endpoints during color selection.")
        case ("color/welshPowell", "improper coloring"):
            spec = ("Coloring/WelshPowell", "colors[candidate] = color", "Inspect why this candidate joined the color class.")
        case ("color/greedy", "improper coloring"):
            spec = ("Coloring/Coloring+Greedy", "unavailable.firstAvailableColor(", "Inspect the colors ruled out by earlier neighbors.")
        case ("communities/louvain", "reported modularity differs from the partition"):
            spec = (
                "CommunityDetection/Louvain", "return internalArcs / total", "Compare the internal edge count and community volumes."
            )
        case ("ordering/smallestLast", "did not remove a minimum-degree vertex"):
            spec = ("VertexOrdering/SmallestLastVertexOrdering", "func removeIncidence", "Inspect degree updates preceding the observed removal.")
        case ("path/bidirectional", "wrong vertex endpoints"), ("path/bidirectional", "path vertex/edge counts disagree"),
            ("path/bidirectional", "edge does not join consecutive vertices"):
            spec = ("ShortestPath/BidirectionalPath", "var vertices = [meeting]", "Check the order of vertices and edges on both sides of the meeting vertex.")
        case ("path/hierarchy", "incorrect distance"):
            spec = ("ShortestPath/ContractionHierarchyQuery", "public func shortestDistance(", "Trace the upward search on this ordered pair.")
        case ("path/hierarchy", "path costs differ"):
            spec = (
                "ShortestPath/ContractionHierarchyPreprocessing", "func cheapestArc(",
                "Compare original edge identities and costs during shortcut unpacking."
            )
        case ("components/dfsDirected", "incorrect component partition"):
            spec = (
                "ConnectedComponents/DepthFirstConnectedComponents", "weak.outgoingEdges(of:",
                "Check that the traversal reaches both endpoints of a directed edge."
            )
        case ("properties/bipartiteBFSDirected", _):
            spec = (
                "GraphProperties/Bipartite/BreadthFirstBipartiteProperty", "for slot in incoming.starts[current]",
                "Check color assignments across incoming edges."
            )
        case ("properties/bipartiteDFSDirected", _), ("properties/bipartite", "incorrect bipartite decision"):
            spec = (
                "GraphProperties/Bipartite/DepthFirstBipartiteProperty", "func conflicts(",
                "Inspect the coloring conflict in the bipartite traversal."
            )
        default: return nil
    }
    return locate("Sources/Graphs/AlgorithmImplementations/" + spec.0 + ".swift", spec.1, spec.2, root: root)
}

func graphPresentation(_ operation: GraphOperation, _ input: Input, _ issue: Issue, root: URL) -> Presentation<Input> {
    let op = operation.id
    let edges = input.edges.enumerated().map { id, e in "#\(id) \(e.source) → \(e.target) (weight \(e.weight), capacity \(e.capacity))" }
    let summary = "Vertices `\(Array(input.vertices))`. Edges in insertion order · " + (edges.isEmpty ? "none" : edges.joined(separator: ", "))
    if operation.family == "weightedCommunities" {
        let listing = input.vertices.sorted { input.order[$0] < input.order[$1] }
        let resolution = Double(input.parameter) / 2
        let algorithm = "Sources/Graphs/AlgorithmImplementations/CommunityDetection/Louvain.swift"
        let worker = "Verification/Sources/GraphProbe/WeightedCommunities.swift"
        return Presentation(
            summary: summary,
            query: "Directed Louvain with resolution \(resolution)",
            details: [
                "Community labels initially follow vertex listing \(listing). Edge weights supply strengths.",
                "Integer scores multiply modularity by twice the squared total strength.",
                "Read counts begin with the listing, then incoming rows and outgoing rows by vertex ID.",
            ],
            inspect: locate(algorithm, "func insertionScore", "Compare the proposed move with staying in the current group.", root: root),
            probe: locate(worker, "case \"\(operation.strategy)\"", "Swift ordering choice", root: root)
        )
    }
    var details: [String] = []
    if operation.lane == .relations, let relation = PathRelation(rawValue: operation.strategy) {
        details.append("Compared the adjacency list with the " + relation.representation + ".")
        if relation == .relabel { details.append("New vertex IDs in original vertex order · `\(input.order)`") }
    }
    if operation.family == "topology" {
        details.append("Adjacency list vertex listing · `\(Array(input.vertices))`")
        let listing = input.vertices.sorted { input.order[$0] < input.order[$1] }
        details.append("Single-pass vertex listing · `\(listing)`")
        if operation.strategy == "priority" { details.append("Even IDs before odd IDs, with ties in readiness order.") }
    }
    if op == "path/hierarchy" { details.append("Contraction ranks by vertex · `\(input.order)`") }
    if let h = input.heuristic { details.append("Heuristic estimates by vertex · `\(h)`") }
    if let grid = input.grid { details.append("Grid width \(grid.width), row-major cell IDs by vertex · `\(grid.cells)`") }
    if op == "traversal/bestFirst" || op == "distance/bfsFiltered" { details.append("Ranks by vertex · `\(input.order)`") }

    if operation.family == "orderedColoring" {
        let listing = input.vertices.sorted { input.order[$0] < input.order[$1] }
        details.append("Single-pass vertex listing · `\(listing)`")
        details.append("Read counts begin with the vertex listing, then incoming rows and outgoing rows in vertex ID order.")
    }
    var comparisonInput = input
    if operation.family == "path", operation.profile.query != .multiGoal, let pair = issue.pair, pair.count == 2 {
        comparisonInput.source = pair[0]
        comparisonInput.target = pair[1]
    }
    func call(_ file: String, _ anchor: String) -> Location? {
        probeCall(file, anchor, root: root)
    }

    let probe: Location?
    let dispatch = "(\"\(operation.family)\", \"\(operation.strategy)\")"
    switch operation.lane {
        case .paths: probe = call("Paths", dispatch)
        case .analysis: probe = call("Analysis", dispatch)
        case .relations: probe = probeCase("PathRelations", operation.strategy, root: root)
        case .search:
            switch op {
                case "distance/multiSourceHops": probe = call("Search", "fromAnyOf(starts).unweightedDistances(")
                case "traversal/multiSourceDepthLimited": probe = call("Search", "fromAnyOf(starts).reachableVertices(")
                default: probe = call("Search", dispatch)
            }
        case .networks:
            if operation.family == "matching" {
                probe = call("Networks", dispatch) ?? call("Matching", "\"\(operation.strategy)\"")
            } else {
                probe = call("Networks", dispatch)
            }
        case .quotients:
            let vertices = input.vertices.sorted { input.order[$0] < input.order[$1] }
            details.append("Vertex listing order · `\(vertices)`")
            if operation.family == "quotient" { details.append("Caller groups · `\(callerGroups(input))`") }
            let anchor: String
            switch (operation.strategy, issue.context["projection"] == .string("reduced")) {
                case ("partition", true): anchor = "reduced.quotient("
                case (_, true): anchor = "components.condensation(in: reduced"
                case ("partition", false): anchor = "direct.quotient("
                case ("kosaraju", false): anchor = "direct.components.condensation(using: .kosaraju())"
                case ("tarjan", false): anchor = "direct.components.condensation(using: .tarjan())"
                default: anchor = "direct.components.condensation()"
            }
            probe = call("Quotients", anchor)
    }
    return Presentation(
        summary: summary,
        query: query(operation, input, issue.pair),
        details: details,
        comparisons: peerOperations(operation, issue.pair).map { ($0, comparisonInput) },
        inspect: implementation(operation, issue, root: root),
        probe: operation.family == "orderedColoring"
            ? locate("Verification/Sources/GraphProbe/OrderedColoring.swift", "case \"\(operation.strategy)\"", "Swift probe call", root: root)
            : probe
    )
}
