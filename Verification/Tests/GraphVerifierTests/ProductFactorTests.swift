import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

@Test func productGenerationLabelsBothFactors() throws {
    let scenario = GraphProduct.strong.scenario
    let discovery = try #require(scenario.discovery)
    var rng = Generator(state: 731)
    var combinations: Set<[ProductFactors.Access]> = []
    for _ in 0 ..< 64 {
        let input = try scenario.generate(&rng)
        let factors = try input.decode(ProductFactors.self)
        let labels = try discovery.classify(input)
        #expect(labels.contains("left factor: \(factors.leftAccess.rawValue)"))
        #expect(labels.contains("right factor: \(factors.rightAccess.rawValue)"))
        combinations.insert([factors.leftAccess, factors.rightAccess])
    }
    #expect(combinations.count == 4)
}

@Test func productReductionPreservesSinglePassSide() throws {
    let scenario = GraphProduct.strong.scenario
    let input = ProductFactors(left: [[1, 1], []], right: [[0]], leftAccess: .singlePass, rightAccess: .stored)
    let issue = VerificationEngine.Issue(rule: "factor row reopened", expected: .null, actual: .null)
    let failure = Observation(output: .null, issue: issue)
    let result = try scenario.reduce(json(input), failure) { _, candidate in
        let smaller = try candidate.decode(ProductFactors.self)
        #expect(smaller.leftAccess == input.leftAccess)
        #expect(smaller.rightAccess == input.rightAccess)
        return smaller.left.isEmpty || smaller.right.isEmpty ? Observation(output: .null, issue: nil) : failure
    }
    let reduced = try result.input.decode(ProductFactors.self)
    #expect(reduced.left == [[]])
    #expect(reduced.right == [[]])
}

@Test func productCheckDetectsReopeningAnEmptyFactorRow() throws {
    let scenario = GraphProduct.strong.scenario
    let input = ProductFactors(left: [[]], right: [[]])
    let row = ProductObservation.Row(outgoing: [], incoming: [], outDegree: 0, inDegree: 0, hops: [0], rereads: ["right incoming"])
    let output = ProductObservation(vertexCount: 1, edgeCount: 0, vertices: [0], edges: [], rows: [row])
    let issue = try #require(try scenario.violation(json(input), json(output)))
    #expect(issue.rule == "factor row reopened")
    #expect(issue.actual == json(["right incoming"]))
    #expect(issue.witness["factor vertices"] == json([0, 0]))
}
