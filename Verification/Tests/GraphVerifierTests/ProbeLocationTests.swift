import Foundation
import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

struct ProbeLocationTests {
    @Test func everyGraphOperationLinksToItsProbe() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let input = Input(count: 2, edges: [], order: [0, 1], source: 0, target: 1, parameter: 1)
        let issue = VerificationEngine.Issue(rule: "unexpected result", expected: .array([]), actual: .array([]))
        for operation in GraphOperation.all {
            let report = graphPresentation(operation, input, issue, root: root)
            guard let probe = report.probe else {
                Issue.record("Missing probe location for \(operation.id)")
                continue
            }
            let source = try String(contentsOf: root.appendingPathComponent(probe.file), encoding: .utf8)
            let lines = source.components(separatedBy: "\n")
            let index = probe.line - 1
            guard lines.indices.contains(index) else {
                Issue.record("Invalid line for \(operation.id) in \(probe.file)")
                continue
            }
            let line = lines[index]
            switch operation.id {
                case "distance/multiSourceHops": #expect(line.contains("unweightedDistances(fromAnyOf:"))
                case "traversal/multiSourceDepthLimited": #expect(line.contains("reachableVertices(fromAnyOf:"))
                default:
                    if operation.lane != .quotients {
                        #expect(line.contains(operation.strategy), "\(operation.id) linked to \(line)")
                    }
            }
        }
    }
}
