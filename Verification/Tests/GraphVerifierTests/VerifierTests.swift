import Foundation
import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

/// Runs the registered contract with the same input/output encoding as a real probe.
func violation(_ id: String, _ input: Input, _ output: JSON) -> VerificationEngine.Issue? {
    do {
        let registry = try ScenarioRegistry(graphScenarios())
        let scenario = try #require(registry[id])
        return try scenario.violation(JSON(encoding: input), output)
    } catch {
        Testing.Issue.record(error)
        return nil
    }
}

private let corpus = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("Corpus")

@Test func historicalIncorrectOutputsStillFailIndependentChecks() throws {
    let registry = try ScenarioRegistry(graphScenarios())
    var rejected: [String: Set<String>] = [:]
    for path in try FileManager.default.contentsOfDirectory(at: corpus, includingPropertiesForKeys: nil) {
        let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: path))
        guard let output = record.output else { continue }
        let scenario = try #require(registry[record.operation])
        let issue = try #require(try scenario.violation(record.input, output))
        rejected[record.operation, default: []].insert(issue.rule)
        if record.operation.hasPrefix("condensation/") {
            #expect(issue.rule == record.failure)
        }
        if record.operation == "path/hierarchy" {
            #expect(issue.pair != nil)
            #expect(issue.expected != issue.actual)
        }
    }
    let historicalStrategies: Set<String> = [
        "matching/blossom", "matching/hopcroftKarp", "matching/hungarianMinimizing", "matching/hungarianMaximizing",
        "path/hierarchy", "path/bidirectional", "color/dsatur", "color/welshPowell",
        "ordering/smallestLast", "properties/bipartite", "communities/louvain",
        "path/savedBellmanFord", "path/savedSPFA",
        "components/dfsDirected", "properties/bipartiteBFSDirected", "properties/bipartiteDFSDirected",
        "forest/prim", "forest/kruskal", "forest/boruvka",
    ]
    #expect(historicalStrategies.isSubset(of: rejected.keys))
    for id in ["condensation/default", "condensation/tarjan", "condensation/kosaraju"] {
        let required: Set<String> = ["repeated quotient vertex scan", "wrong quotient crossing edges"]
        #expect(required.isSubset(of: rejected[id] ?? []))
    }
}

private func graph(_ count: Int, _ arcs: [(Int, Int, Int)], source: Int? = nil, target: Int? = nil) -> Input {
    Input(
        count: count,
        edges: arcs.map { Arc(source: $0.0, target: $0.1, weight: $0.2, capacity: 1) },
        order: Array(0 ..< count),
        source: source,
        target: target,
        parameter: 1
    )
}

@Test func seededInputsStayInTheOperationDomain() throws {
    let ids = GraphOperation.all.map(\.id)
    #expect(Set(ids).count == ids.count)
    #expect(try ScenarioRegistry(graphScenarios()).ids.starts(with: ids))
    for operation in GraphOperation.all {
        var a = Generator(state: 72601)
        var b = Generator(state: 72601)
        for _ in 0 ..< 32 {
            let input = a.graph(operation.profile)
            #expect(input == b.graph(operation.profile))
            try input.validate(for: operation)
            if operation.profile.weights == .finiteSigned {
                for v in input.vertices { #expect(!input.distances(from: v, arcs: input.edges).negativeCycle) }
            }
        }
    }
}

@Test func additionalDijkstraScenarioReusesTheWorkerAndShrinksUnderItsOwnID() throws {
    let dijkstra = try #require(GraphOperation.named("path/dijkstra"))
    let zeroCost = dijkstra.scenario(id: "path/dijkstra-zero") { _ in
        graph(3, [(0, 2, 0), (1, 1, 0)], source: 0, target: 2)
    }
    let registry = try ScenarioRegistry([dijkstra.scenario(), zeroCost])
    let scenario = try #require(registry["path/dijkstra-zero"])
    #expect(scenario.workerOperation == "path/dijkstra")

    var rng = Generator(state: 42)
    let input = try scenario.generate(&rng)
    let correct = json(Route(source: 0, destination: 2, vertices: [0, 2], edges: [0]))
    #expect(try scenario.violation(input, correct) == nil)
    let failure = try #require(try scenario.violation(input, .null))
    let reduced = try scenario.reduce(input, Observation(output: .null, issue: failure)) { id, candidate in
        #expect(id == scenario.id)
        return try Observation(output: .null, issue: scenario.violation(candidate, .null))
    }
    let minimal = try reduced.input.decode(Input.self)
    #expect(minimal.count == 2 && minimal.edges.count == 1 && minimal.edges[0].weight == 0)
    #expect(reduced.observation.issue?.rule == "wrong reachability")
}

@Test func anIndependentAlgorithmCanUseThePointToPointPathContract() throws {
    let custom = GraphOperation(family: "path", strategy: "custom", lane: .paths, profile: .init(query: .endpoints))
    #expect(GraphOperation.named(custom.id) == nil)
    let scenario = custom.scenario { _ in graph(3, [(0, 2, 1), (0, 2, 9)], source: 0, target: 2) }
    let registry = try ScenarioRegistry([scenario])
    #expect(registry[custom.id]?.workerOperation == custom.id)

    var rng = Generator(state: 1)
    let input = try scenario.generate(&rng)
    let incorrect = json(Route(source: 0, destination: 2, vertices: [0, 2], edges: [1]))
    let failure = try #require(try scenario.violation(input, incorrect))
    #expect(failure.rule == "path costs differ")
    let reduced = try scenario.reduce(input, Observation(output: incorrect, issue: failure)) { _, candidate in
        let sample = try candidate.decode(Input.self)
        let route = Route(source: sample.source!, destination: sample.target!, vertices: [sample.source!, sample.target!], edges: [1])
        let output = json(route)
        return try Observation(output: output, issue: scenario.violation(candidate, output))
    }
    let minimal = try reduced.input.decode(Input.self)
    #expect(minimal.count == 2 && minimal.edges.count == 2)
    #expect(reduced.observation.issue?.rule == "path costs differ")
}

@Test func replacementScenarioSuppliesItsOwnGraphContract() throws {
    let algorithm = try #require(GraphOperation.named("distance/weighted"))
    let replacement = algorithm.scenario(check: { graph, output in
        let actual = try output.decode([Int?].self)
        try require(actual.count == graph.count, "missing vertices", graph.count, actual.count)
    })
    let registry = try ScenarioRegistry(graphScenarios(custom: [replacement]))
    let scenario = try #require(registry[algorithm.id])
    let input = json(graph(2, [], source: 0, target: 1))
    #expect(try scenario.violation(input, .array([]))?.rule == "missing vertices")
}

@Test func independentCertificatesRejectSuboptimalWitnessesAndAcceptTies() {
    let g = graph(3, [(0, 1, 1), (0, 1, 5), (1, 2, 1), (0, 2, 2)], source: 0, target: 2)
    func path(_ edges: [Int], _ vertices: [Int]) -> JSON { json(Route(source: 0, destination: 2, vertices: vertices, edges: edges)) }
    #expect(violation("path/dijkstra", g, path([3], [0, 2])) == nil)
    #expect(violation("path/dijkstra", g, path([0, 2], [0, 1, 2])) == nil)
    #expect(violation("path/dijkstra", g, path([1, 2], [0, 1, 2]))?.rule == "path costs differ")
    let costlyFlow = Flow(value: 1, flows: [0, 1, 1, 0], cost: 6, feasible: true)
    #expect(violation("flow/minCost", g, json(costlyFlow))?.rule == "nonoptimal flow cost")
    #expect(violation("flow/minCost", g, json(Flow(value: 1, flows: [0, 0, 0, 1], cost: 2, feasible: true))) == nil)
    #expect(violation("forest/prim", g, json(Forest(vertices: [0, 1, 2], edges: [1, 2], weight: 6)))?.rule == "nonminimum forest")
    #expect(violation("cut/stoerWagner", g, json(Cut(left: [2], right: [0, 1], edges: [2, 3], members: [4, 5, 6, 7], weight: 3))) == nil)
}

@Test func eigenvectorChecksEverySnapshotAndTheReturnedScores() {
    // Two arcs from 0 to 1, plus a zero-strength loop on 0 and an isolate.
    let input = graph(3, [(0, 1, 1), (0, 1, 2), (0, 0, 0)])
    let zero = [0.0, 0.0, 0.0]
    let weighted = [[0.0, 1.0, 0.0], zero, zero, zero, zero]
    let id = "eigenvector/weighted"
    #expect(violation(id, input, json(weighted)) == nil)
    #expect(violation(id, input, json([zero, zero, zero, zero, zero]))?.rule == "incorrect eigenvector score")
    #expect(violation(id, input, json(weighted.dropLast()))?.rule == "incorrect eigenvector trace length")
    #expect(violation(id, input, json(weighted.dropLast() + [weighted[0]]))?.rule == "incorrect eigenvector score")
    #expect(violation("eigenvector/incoming", input, json(weighted))?.rule == "incorrect eigenvector score")
    #expect(violation("eigenvector/reversed", input, json(weighted))?.rule == "incorrect eigenvector score")
    #expect(violation(id, graph(1, []), json([[1.0]])) == nil)
    #expect(violation(id, graph(0, []), json([[]] as [[Double]])) == nil)
}

@Test func reverseCuthillMcKeeRanksSiblingsByDistinctNeighbors() {
    let id = "ordering/reverseCuthillMcKee"
    let triangle = [(0, 2, 0), (1, 2, 0), (0, 1, 0)]
    // Read backwards, the search starts at 0. Both siblings have two neighbors.
    for extra in [(0, 2, 0), (2, 0, 0), (2, 2, 0)] {
        let input = graph(3, triangle + [extra])
        #expect(violation(id, input, json([1, 2, 0])) == nil)
    }

    // Vertex 1 has three neighbors and must follow vertex 4, which has only two.
    let cycle = graph(5, [(0, 1, 0), (1, 2, 0), (2, 3, 0), (3, 4, 0), (4, 0, 0), (1, 3, 0)])
    #expect(violation(id, cycle, json([2, 3, 1, 4, 0])) == nil)
    #expect(violation(id, cycle, json([3, 2, 4, 1, 0]))?.rule == "RCM violates parent or sibling degree order")
}

@Test func planarityDecisionsDistinguishDensityFromExactTests() {
    let k33 = graph(6, (0 ..< 3).flatMap { a in (3 ..< 6).map { (a, $0, 1) } })
    for name in ["leftRight", "eulerFormula"] {
        #expect(violation("planarity/" + name, k33, json(false)) == nil)
        #expect(violation("planarity/" + name, k33, json(true))?.rule == "incorrect planarity decision")
    }
    #expect(violation("planarity/edgeBound", k33, json(true)) == nil)
    #expect(violation("planarity/edgeBound", k33, json(false))?.rule == "incorrect planar edge bound")
    let k5 = graph(5, (0 ..< 5).flatMap { a in ((a + 1) ..< 5).map { (a, $0, 1) } })
    #expect(violation("planarity/edgeBound", k5, json(true))?.rule == "incorrect planar edge bound")
    let parallel = graph(5, Array(repeating: [(0, 1, 1), (1, 0, 1), (2, 2, 1)], count: 5).flatMap { $0 })
    #expect(violation("planarity/edgeBound", parallel, json(true)) == nil)
    #expect(violation("planarity/edgeBound", graph(0, []), json(true)) == nil)
    #expect(violation("drawing/observedLeftRight", parallel, .null)?.rule == "incorrect drawing existence")
    #expect(violation("drawing/observedLeftRight", k33, .null) == nil)
}

@Test func planarityChecksExistenceAndTheWitnessIndependently() {
    let k33 = graph(6, (0 ..< 3).flatMap { a in (3 ..< 6).map { (a, $0, 1) } })
    let edges = k33.edges.map { [$0.source, $0.target] }
    #expect(violation("drawing/chrobakPayne", k33, .null) == nil)
    #expect(violation("planarity/embedding", k33, json(Embedding(rotation: nil, branches: Array(0 ..< 6), edges: edges, kind: "K33"))) == nil)
    #expect(violation("planarity/embedding", k33, json(Embedding(rotation: nil, branches: Array(0 ..< 6), edges: edges, kind: "K5"))) != nil)
    var subdivision = graph(7, [], source: nil, target: nil)
    subdivision.edges = Array(k33.edges.dropFirst()) + graph(7, [(0, 6, 1), (6, 3, 1)]).edges
    #expect(violation("drawing/chrobakPayne", subdivision, .null) == nil)
    let square = graph(4, [(0, 1, 1), (1, 2, 1), (2, 3, 1), (3, 0, 1)])
    #expect(violation("drawing/chrobakPayne", square, json([[0, 0], [1, 1], [0, 1], [1, 0]]))?.rule == "drawing has crossing edges")
    #expect(violation("drawing/chrobakPayne", square, json([[0, 0], [1, 0], [1, 1], [0, 1]])) == nil)
    let k4 = graph(4, (0 ..< 4).flatMap { a in ((a + 1) ..< 4).map { (a, $0, 1) } })
    let rotation = k4.vertices.map { k4.neighbors($0, undirected: true).sorted() }
    #expect(
        violation("planarity/embedding", k4, json(Embedding(rotation: rotation, branches: nil, edges: nil, kind: nil)))?.rule
            == "rotation fails planar embedding check"
    )
}

@Test func reductionPreservesPairAndReportsFreshOutput() throws {
    let input = graph(4, [(1, 3, 3), (1, 3, 1), (0, 0, 0)], source: 0, target: 0)
    let hierarchy = try #require(GraphOperation.named("path/hierarchy"))
    func run(_ g: Input) -> Observation {
        let arc = g.edges.first { $0.weight == 3 }
        let pair = arc.map { [$0.source, $0.target] } ?? [0, 0]
        let issue = VerificationEngine.Issue(rule: "incorrect distance", expected: .integer(1), actual: .integer(3), context: ["pair": json(pair)])
        return Observation(output: .integer(3), issue: issue)
    }
    let observation = run(input)
    let reduced = try reduce(hierarchy, input, observation, evaluate: run)
    #expect(reduced.input.count == 2)
    #expect(reduced.input.edges.count == 1)
    #expect(reduced.observation.issue?.pair == [0, 1])
    #expect(reduced.status.contains("smallest"))
    let interrupted = try reduce(hierarchy, input, observation) { _ in
        Observation(output: nil, issue: VerificationEngine.Issue(rule: "stopped", expected: .null, actual: .null, process: true))
    }
    #expect(interrupted.input == input)
    #expect(interrupted.status.contains("incomplete"))
}

@Test func forestIncidencesFollowTheChosenOptimumInAnyRowOrder() {
    // All three spanning trees are optimal. Select the last two links.
    let g = graph(3, [(2, 0, 1), (1, 0, 1), (1, 2, 1)])
    var result = Forest(vertices: [2, 0, 1], edges: [2, 1], weight: 2)
    result.members = [4, 5, 2, 3]
    result.sources = [nil, nil, 1, 0, 1, 2]
    result.destinations = [nil, nil, 0, 1, 2, 1]
    result.outgoing = [[3], [4, 2], [5]]
    result.incoming = [[2], [5, 3], [4]]
    result.lookup = [[nil, 3, nil], [2, nil, 4], [nil, 5, nil]]
    for id in ["forest/boruvka", "forest/kruskal", "forest/prim"] {
        #expect(violation(id, g, json(result)) == nil)
    }
}
