import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

private func matchingGraph(_ count: Int, _ edges: [(Int, Int, Int)]) -> Input {
    Input(
        count: count,
        edges: edges.map { Arc(source: $0.0, target: $0.1, weight: $0.2, capacity: 1) },
        order: Array(0 ..< count),
        source: nil,
        target: nil,
        parameter: 0
    )
}

@Test func generalMatchingChecksOddCyclesLoopsAndAugmentations() throws {
    // Triangle with a leaf. A loop cannot pair vertex 3 with itself.
    let g = matchingGraph(4, [(0, 1, 0), (1, 2, 0), (2, 0, 0), (3, 0, 0), (3, 3, 0)])
    let id = "matching/blossom"
    let loop = Pairs(size: 2, partners: [1, 0, nil, 3], edges: [0, 4])
    #expect(violation(id, g, json(loop))?.rule == "matching edges disagree with partners")
    let maximal = Pairs(size: 1, partners: [1, 0, nil, nil], edges: [0])
    #expect(violation(id, g, json(maximal))?.rule == "nonmaximum matching")
    let maximum = Pairs(size: 2, partners: [3, 2, 1, 0], edges: [3, 1])
    try checkPairs(g, "blossom", maximum)
}

@Test func assignmentChecksCardinalityBeforeCostAndRetainsParallelEdgeIDs() throws {
    let g = matchingGraph(4, [(0, 1, -5), (0, 1, 6), (0, 3, 10), (2, 1, 0), (2, 3, 3)])
    let cheapest = Pairs(size: 2, partners: [1, 0, 3, 2], edges: [0, 4])
    let parallel = Pairs(size: 2, partners: [1, 0, 3, 2], edges: [1, 4])
    let highest = Pairs(size: 2, partners: [3, 2, 1, 0], edges: [2, 3])
    let smaller = Pairs(size: 1, partners: [1, 0, nil, nil], edges: [0])
    let minimize = "matching/hungarianMinimizing"
    let maximize = "matching/hungarianMaximizing"
    #expect(violation(minimize, g, json(smaller))?.rule == "nonmaximum matching")
    #expect(violation(minimize, g, json(parallel))?.rule == "nonoptimal assignment cost")
    #expect(violation(maximize, g, json(parallel))?.rule == "nonoptimal assignment cost")
    try checkPairs(g, "hungarianMinimizing", cheapest)
    try checkPairs(g, "hungarianMaximizing", highest)
    try checkPairs(g, "hopcroftKarp", parallel)
}

@Test func assignmentWeightsStayExactlyRepresentable() throws {
    let operation = try #require(GraphOperation.named("matching/hungarianMinimizing"))
    let bound = Input.maximumEdgeValue
    try matchingGraph(2, [(0, 1, -bound), (0, 1, bound)]).validate(for: operation)
    for weight in [Int.min, Int.max] {
        let input = matchingGraph(2, [(0, 1, weight)])
        #expect(throws: Usage.self) { try input.validate(for: operation) }
    }
}

@Test(arguments: [3, 4, 8])
func bipartiteReductionPreservesPartitionOrderAndOriginalPair(_ count: Int) throws {
    let source = count == 3 ? 2 : 0
    let target = count == 3 ? 1 : count - 1
    let graph = matchingGraph(count, [(source, target, -1), (source, target, 4)])
    let operation = try #require(GraphOperation.named("matching/hungarianMinimizing"))
    func run(_ input: Input) throws -> Observation {
        try input.validate(for: operation)
        guard input.edges.count == 2, let edge = input.edges.first else { return Observation(output: .null, issue: nil) }
        let issue = VerificationEngine.Issue(
            rule: "accepted unselected parallel edge",
            expected: json([] as [Int]),
            actual: json([1]),
            context: ["pair": json([edge.source, edge.target])]
        )
        return Observation(output: json(input), issue: issue)
    }
    let reduced = try reduce(operation, graph, run(graph), evaluate: run)
    #expect(reduced.input.count == 2)
    #expect(reduced.input.edges.map(\.weight) == [-1, 4])
    #expect(reduced.observation.issue?.pair == [0, 1])
    #expect(reduced.input.order == (source < target ? [0, 1] : [1, 0]))
}
