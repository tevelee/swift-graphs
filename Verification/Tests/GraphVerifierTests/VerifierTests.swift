import Foundation
import Testing
import VerificationModel

@testable import GraphVerifier

private let corpus = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("Corpus")

@Test func historicalIncorrectOutputsStillFailIndependentChecks() throws {
    var rejected: Set<String> = []
    for path in try FileManager.default.contentsOfDirectory(at: corpus, includingPropertiesForKeys: nil) {
        let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: path))
        guard let output = record.output else { continue }
        let issue = try #require(violation(record.operation, record.input, output))
        rejected.insert(record.operation)
        if record.operation == "path/hierarchy" {
            #expect(issue.pair != nil)
            #expect(issue.expected != issue.actual)
        }
    }
    let historicalStrategies: Set<String> = [
        "path/hierarchy", "path/bidirectional", "color/dsatur", "color/welshPowell",
        "ordering/smallestLast", "properties/bipartite", "communities/louvain",
    ]
    #expect(historicalStrategies.isSubset(of: rejected))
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
    #expect(Set(operations).count == operations.count)
    for op in operations {
        var a = Generator(state: 72601)
        var b = Generator(state: 72601)
        for _ in 0 ..< 32 {
            let input = a.graph(op)
            #expect(input == b.graph(op))
            try input.validate(for: op)
            if ["distance/johnson", "distance/spfa", "distance/bellmanFord", "distance/floydWarshall", "flow/minCost"].contains(op) {
                for v in input.vertices { #expect(!input.distances(from: v, arcs: input.edges).negativeCycle) }
            }
        }
    }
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
    #expect(violation("cut/stoerWagner", g, json(Cut(left: [2], right: [0, 1], edges: [2, 3], weight: 3))) == nil)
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
    func run(_ op: String, _ g: Input) -> Observation {
        let arc = g.edges.first { $0.weight == 3 }
        let pair = arc.map { [$0.source, $0.target] } ?? [0, 0]
        let issue = Issue(rule: "incorrect distance", expected: .integer(1), actual: .integer(3), pair: pair)
        return Observation(output: .integer(3), issue: issue)
    }
    let observation = run("path/hierarchy", input)
    let reduced = try reduce("path/hierarchy", input, observation, evaluate: run)
    #expect(reduced.input.count == 2)
    #expect(reduced.input.edges.count == 1)
    #expect(reduced.observation.issue?.pair == [0, 1])
    #expect(reduced.status.contains("smallest"))
    let interrupted = try reduce("path/hierarchy", input, observation) { _, _ in
        Observation(output: nil, issue: Issue(rule: "stopped", expected: .null, actual: .null, process: true))
    }
    #expect(interrupted.input == input)
    #expect(interrupted.status.contains("incomplete"))
}
