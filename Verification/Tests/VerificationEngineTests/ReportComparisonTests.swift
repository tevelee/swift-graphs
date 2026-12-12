import Foundation
import Testing

@testable import VerificationEngine

@Test func reportUsesOnlyInstalledPeersThatAcceptTheReducedInput() throws {
    struct Sample: Codable {
        let value: Int
        let label: String
    }
    struct PeerInput: Codable { let value: Int }

    let sample = Sample(value: 2, label: "primary setup")
    let primary = VerificationScenario(
        "primary",
        input: Sample.self,
        generate: { _ in sample },
        check: { _, _ in },
        present: { value, _, _ in
            Presentation(comparisons: [("available", value), ("uninstalled", value), ("negative", value)])
        }
    )
    let available = VerificationScenario("available", input: PeerInput.self, generate: { _ in PeerInput(value: 2) }, check: { _, _ in })
    let negative = VerificationScenario(
        "negative",
        input: PeerInput.self,
        generate: { _ in PeerInput(value: -2) },
        validate: { if $0.value >= 0 { throw Usage("a negative number is required") } },
        check: { _, _ in }
    )
    let registry = try ScenarioRegistry([primary, available, negative])
    var report = Report(root: FileManager.default.temporaryDirectory, registry: registry)
    let issue = VerificationEngine.Issue(rule: "incorrect value", expected: .integer(2), actual: .integer(0))
    let failure = Observation(output: issue.actual, issue: issue)
    var calls: [String] = []
    _ = try report.record(primary.id, json(sample), failure, origin: "test", seed: nil) { peer, input in
        calls.append(peer)
        #expect(input == .object(["value": .integer(2)]))
        return Observation(output: .integer(2), issue: nil)
    }
    #expect(calls == [available.id])
    #expect(report.findings.first?.comparisons.map(\.operation) == [available.id])
}
