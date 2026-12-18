import Foundation
import Testing
import VerificationEngine
import VerificationModel

@testable import GraphVerification

struct ColoringContractTests {
    @Test(arguments: ["color/greedy", "color/dsatur", "color/welshPowell"])
    func aLoopCannotHideAnUnrelatedConflict(operation: String) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let scenario = try #require(GraphOperation.all.first { $0.id == operation })
        let loop = Arc(source: 0, target: 0, weight: 1, capacity: 1)
        let edge = Arc(source: 2, target: 1, weight: 1, capacity: 1)
        for (edges, firstConflict) in [([loop, edge, edge], 1), ([edge, loop, edge], 0)] {
            let input = Input(count: 3, edges: edges, order: [0, 1, 2], source: 0, target: 2, parameter: 2)
            let valid = Coloring(colors: [0, 0, 1], count: 2, proper: false)
            #expect(violation(operation, input, json(valid)) == nil)

            var wrongStatus = valid
            wrongStatus.proper = true
            #expect(violation(operation, input, json(wrongStatus))?.rule == "incorrect coloring status")

            let invalid = Coloring(colors: [0, 0, 0], count: 1, proper: false)
            let issue = try #require(violation(operation, input, json(invalid)))
            #expect(issue.rule == "improper coloring")
            #expect(issue.witness["edge ID"] == json(firstConflict))
            #expect(issue.witness["endpoints"] == json([2, 1]))
            let report = graphPresentation(scenario, input, issue, root: root)
            #expect(report.inspect != nil)
            #expect(report.probe != nil)
        }
    }
}
