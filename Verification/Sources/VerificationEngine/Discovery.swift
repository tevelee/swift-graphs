/// Label inputs with observable properties. Optional mutations can explore the neighborhood
/// of previously selected inputs that introduced a new combination of labels.
package struct Discovery<Sample> {
    let classify: (Sample) throws -> Set<String>
    let mutate: ((Sample, inout Generator) throws -> Sample)?

    package init(classify: @escaping (Sample) throws -> Set<String>, mutate: ((Sample, inout Generator) throws -> Sample)? = nil) {
        self.classify = classify
        self.mutate = mutate
    }
}

private struct FeaturePair: Hashable {
    let first, second: String
}

private struct Candidate {
    let input: JSON
    let features: [String]
    let pairs: Set<FeaturePair>
    let mutated: Bool

    init(_ input: JSON, discovery: Discovery<JSON>, mutated: Bool) throws {
        self.input = input
        self.mutated = mutated
        let labels = try discovery.classify(input).sorted()
        features = labels
        pairs = Set(
            labels.indices.flatMap { i in
                labels[..<i].map { FeaturePair(first: $0, second: labels[i]) }
            }
        )
    }
}

/// State is scoped to one scenario and one run. Only selected inputs count toward coverage.
struct DiscoveryRun {
    private var combinations: Set<[String]> = []
    private var pairs: Set<FeaturePair> = []
    private(set) var hits: [String: Int] = [:]
    private(set) var mutations = 0
    private(set) var examples: [NamedCase] = []
    var pairCount: Int { pairs.count }

    /// Once the pair scores tie, prefer a new combination of all the labels.
    private func novelty(_ candidate: Candidate) -> (Int, Int) {
        let gain = candidate.features.count { hits[$0] == nil } + candidate.pairs.subtracting(pairs).count
        let fresh = !candidate.features.isEmpty && !combinations.contains(candidate.features)
        return (gain, fresh ? 1 : 0)
    }

    mutating func select(_ scenario: VerificationScenario, candidates: Int, rng: inout Generator, extra: inout Generator) throws -> JSON {
        let first = try scenario.generate(&rng)
        guard let discovery = scenario.discovery else { return first }
        var best = try Candidate(first, discovery: discovery, mutated: false)
        var score = novelty(best)
        for index in 1 ..< candidates {
            let alternative: Candidate
            if !index.isMultiple(of: 2), !examples.isEmpty, let mutate = discovery.mutate {
                let parent = examples[extra.draw(0 ... examples.count - 1)].record.input
                alternative = try Candidate(mutate(parent, &extra), discovery: discovery, mutated: true)
            } else {
                alternative = try Candidate(scenario.generate(&extra), discovery: discovery, mutated: false)
            }
            let gain = novelty(alternative)
            if gain > score {
                best = alternative
                score = gain
            }
        }
        if !best.features.isEmpty && combinations.insert(best.features).inserted {
            let record = Record(operation: scenario.id, input: best.input, replayFallback: scenario.replayFallback)
            examples.append(NamedCase(name: best.features.joined(separator: " · "), record: record))
        }
        if best.mutated { mutations += 1 }
        for label in best.features { hits[label, default: 0] += 1 }
        pairs.formUnion(best.pairs)
        return best.input
    }
}
