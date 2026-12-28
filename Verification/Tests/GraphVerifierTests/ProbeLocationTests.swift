import Foundation
import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

struct ProbeLocationTests {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    private let issue = VerificationEngine.Issue(rule: "unexpected result", expected: .array([]), actual: .array([]))

    @Test func everyScenarioLinksToItsProbe() throws {
        for scenario in graphScenarios() {
            var rng = Generator(state: 72601)
            let input = try scenario.generate(&rng)
            let report = try scenario.present(input, issue, root: root)
            guard let probe = report.probe else {
                Issue.record("Missing probe location for \(scenario.id)")
                continue
            }
            let line = try sourceLine(probe)
            switch scenario.id {
                case "distance/multiSourceHops": #expect(line.contains("fromAnyOf(starts).unweightedDistances("))
                case "traversal/multiSourceDepthLimited": #expect(line.contains("fromAnyOf(starts).reachableVertices("))
                case FamilyQuery.id: #expect(probe.file.hasSuffix("/FamilyQuery.swift"))
                default:
                    if GraphOperation.named(scenario.id)?.lane != .quotients {
                        let strategy = try #require(scenario.id.split(separator: "/").last)
                        #expect(line.contains(strategy), "\(scenario.id) linked to \(line)")
                    }
            }
        }
    }

    @Test(arguments: GraphFamily.allCases)
    func graphFamilySelectsItsOwnConstruction(_ family: GraphFamily) throws {
        let query = FamilyQuery(family, size: family.sizes.lowerBound, right: family == .completeBipartite ? 1 : nil, vertex: 0)
        let report = try FamilyQuery.scenario.present(JSON(encoding: query), issue, root: root)
        let line = try sourceLine(#require(report.probe))
        #expect(line.contains("case .\(family.rawValue):"))
    }

    private func sourceLine(_ location: Location) throws -> String {
        let source = try String(contentsOf: root.appendingPathComponent(location.file), encoding: .utf8)
        let lines = source.components(separatedBy: "\n")
        let index = location.line - 1
        try #require(lines.indices.contains(index))
        return lines[index]
    }
}
