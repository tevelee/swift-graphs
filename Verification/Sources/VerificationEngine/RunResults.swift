import Foundation

/// One fixed input, or the first failing input in a generated batch.
struct CaseResult: Encodable {
    let name: String
    let outcome: String
    let issue: Issue?

    init(name: String, issue: Issue?) {
        self.name = name
        self.issue = issue
        self.outcome = issue == nil ? "passed" : "failed"
    }
}

struct Row: Encodable {
    let operation: String
    var discovery = DiscoveryRun()
    private(set) var replayResults: [CaseResult] = []
    private(set) var generated = 0
    private(set) var generatedFailures = 0
    private(set) var firstGeneratedFailure: CaseResult?

    var replays: Int { replayResults.count }
    var failureCount: Int { replayResults.filter { $0.issue != nil }.count + generatedFailures }
    var failed: Bool { generatedFailures > 0 || replayResults.contains { $0.issue != nil } }

    mutating func recordReplay(_ name: String, issue: Issue?) {
        replayResults.append(CaseResult(name: name, issue: issue))
    }

    mutating func recordGenerated(issue: Issue?) {
        generated += 1
        if let issue {
            generatedFailures += 1
            if firstGeneratedFailure == nil { firstGeneratedFailure = CaseResult(name: "generated example \(generated)", issue: issue) }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case operation, replays, generated, failed, replayResults, generatedFailures, firstGeneratedFailure, featureHits, featurePairs, mutations
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(operation, forKey: .operation)
        try c.encode(replays, forKey: .replays)
        try c.encode(generated, forKey: .generated)
        try c.encode(failed, forKey: .failed)
        try c.encode(replayResults, forKey: .replayResults)
        try c.encode(generatedFailures, forKey: .generatedFailures)
        if !discovery.hits.isEmpty {
            try c.encode(discovery.hits, forKey: .featureHits)
            try c.encode(discovery.pairCount, forKey: .featurePairs)
            try c.encode(discovery.mutations, forKey: .mutations)
        }
        try c.encodeIfPresent(firstGeneratedFailure, forKey: .firstGeneratedFailure)
    }
}

struct RunTotals {
    var replays = 0, generated = 0, failures = 0

    init(_ rows: [Row]) {
        for row in rows {
            replays += row.replays
            generated += row.generated
            failures += row.failureCount
        }
    }

    var description: String {
        let total = replays + generated
        return "\(total) \(total == 1 ? "input" : "inputs") · \(total - failures) passed · \(failures) failed"
    }
}
