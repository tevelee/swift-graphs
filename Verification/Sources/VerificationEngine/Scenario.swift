import Foundation

/// A worker response together with any discrepancy found by the scenario's checker.
package struct Observation {
    package let output: JSON?
    package let issue: Issue?

    package init(output: JSON?, issue: Issue?) {
        self.output = output
        self.issue = issue
    }
}

package typealias Evaluate<Sample> = (String, Sample) throws -> Observation

package struct Reduction<Sample> {
    package var input: Sample
    package var observation: Observation
    package var probes: Int
    package var status: String

    package init(input: Sample, observation: Observation, probes: Int = 0, status: String = "original input") {
        self.input = input
        self.observation = observation
        self.probes = probes
        self.status = status
    }
}

package typealias Reducer<Sample> = (Sample, Observation, (Sample) throws -> Observation) throws -> Reduction<Sample>

/// One reproducible input distribution and its correctness contract. Several scenarios
/// can exercise the same worker operation with different generators, checks and reducers.
package struct VerificationScenario {
    package private(set) var id: String
    package let workerOperation: String
    /// An installed scenario with the same contract that can replay concrete inputs on its own.
    package private(set) var replayFallback: String?
    private(set) var generate: (inout Generator) throws -> JSON
    private(set) var discovery: Discovery<JSON>?
    let canonicalInput: (JSON) throws -> JSON
    let violation: (JSON, JSON) throws -> Issue?
    private let simplifyInput: Reducer<JSON>
    private let reduceInput: Reducer<JSON>
    let metrics: (JSON) throws -> [String: Int]
    private let presentation: (JSON, Issue, URL) throws -> Presentation<JSON>

    package init<Sample: Codable>(
        _ id: String,
        input: Sample.Type,
        workerOperation: String? = nil,
        replayFallback: String? = nil,
        generate: @escaping (inout Generator) throws -> Sample,
        discovery: Discovery<Sample>? = nil,
        validate: @escaping (Sample) throws -> Void = { _ in },
        check: @escaping (Sample, JSON) throws -> Void,
        simplify: Reducer<Sample>? = nil,
        reduce: Reducer<Sample>? = nil,
        metrics: @escaping (Sample) -> [String: Int] = { _ in [:] },
        present: @escaping (Sample, Issue, URL) -> Presentation<Sample> = { _, _, _ in .init() }
    ) {
        self.id = id
        self.workerOperation = workerOperation ?? id
        self.replayFallback = replayFallback

        func wireInput(_ sample: Sample) throws -> JSON {
            try validate(sample)
            return try JSON(encoding: sample)
        }

        self.generate = { try wireInput(generate(&$0)) }
        self.discovery = discovery.map { plugin in
            Discovery<JSON>(
                classify: { try plugin.classify($0.decode(Sample.self)) },
                mutate: plugin.mutate.map { mutate in
                    { input, rng in try wireInput(mutate(input.decode(Sample.self), &rng)) }
                }
            )
        }
        self.canonicalInput = { try wireInput($0.decode(Sample.self)) }
        self.violation = { input, output in
            let sample = try input.decode(Sample.self)
            do {
                try check(sample, output)
                return nil
            } catch let issue as Issue {
                return issue
            } catch {
                return Issue(
                    rule: "invalid output shape",
                    expected: .string("a valid \(id) result"),
                    actual: output,
                    witness: ["decoding error": .string(String(describing: error))]
                )
            }
        }

        func adapt(_ reducer: Reducer<Sample>?) -> Reducer<JSON> {
            { input, observation, evaluate in
                guard let issue = observation.issue, !issue.process, let reducer else {
                    let status = observation.issue?.process == true ? "original input; probe did not return a semantic output" : "original input"
                    return Reduction(input: input, observation: observation, status: status)
                }
                let reduced = try reducer(input.decode(Sample.self), observation) { candidate in
                    try evaluate(wireInput(candidate))
                }
                return try Reduction(
                    input: wireInput(reduced.input),
                    observation: reduced.observation,
                    probes: reduced.probes,
                    status: reduced.status
                )
            }
        }

        self.simplifyInput = adapt(simplify)
        self.reduceInput = adapt(reduce)
        self.metrics = { try metrics($0.decode(Sample.self)) }
        self.presentation = { input, issue, root in
            let p = try present(input.decode(Sample.self), issue, root)
            return try Presentation(
                summary: p.summary,
                query: p.query,
                details: p.details,
                comparisons: p.comparisons.map { ($0.operation, try JSON(encoding: $0.input)) },
                inspect: p.inspect,
                probe: p.probe
            )
        }
    }

    /// Reuse the installed worker, checker and reducer with a new seeded source of inputs.
    package func varyingInputs<Sample: Encodable>(
        id: String,
        generate: @escaping (inout Generator) throws -> Sample
    ) -> Self {
        var variant = replaying(as: id)
        // A custom distribution may impose tighter constraints than the base contract.
        if let discovery { variant.discovery = Discovery(classify: discovery.classify) }
        variant.generate = { rng in try canonicalInput(JSON(encoding: generate(&rng))) }
        return variant
    }

    /// Keep a saved distribution's identity when replay only has its base contract installed.
    func replaying(as id: String) -> Self {
        var variant = self
        variant.id = id
        variant.replayFallback = replayFallback ?? self.id
        return variant
    }

    func simplify(_ input: JSON, _ failure: Observation, evaluate: Evaluate<JSON>) throws -> Reduction<JSON> {
        try simplifyInput(input, failure) { try evaluate(id, $0) }
    }

    func reduce(_ input: JSON, _ failure: Observation, evaluate: Evaluate<JSON>) throws -> Reduction<JSON> {
        try reduceInput(input, failure) { try evaluate(id, $0) }
    }

    func present(_ input: JSON, _ issue: Issue, root: URL) throws -> Presentation<JSON> {
        try presentation(input, issue, root)
    }
}

/// Registration order is the listing and execution order. Each scenario gets its own seeded stream.
package struct ScenarioRegistry {
    private var scenarios: [String: VerificationScenario] = [:]
    package private(set) var ids: [String] = []

    package init(_ plugins: [VerificationScenario]) throws {
        for scenario in plugins { try register(scenario) }
    }

    mutating func register(_ scenario: VerificationScenario) throws {
        guard !scenario.id.isEmpty else { throw Usage("empty scenario ID") }
        guard scenarios[scenario.id] == nil else { throw Usage("duplicate scenario \(scenario.id)") }
        scenarios[scenario.id] = scenario
        ids.append(scenario.id)
    }

    package subscript(_ id: String) -> VerificationScenario? { scenarios[id] }

    func select(_ selectors: Set<String>) throws -> [String] {
        func matches(_ id: String, _ selector: String) -> Bool {
            id == selector || id.hasPrefix(selector + "/")
        }
        for selector in selectors where !ids.contains(where: { matches($0, selector) }) {
            throw Usage("unknown selector \(selector)")
        }
        return ids.filter { id in selectors.isEmpty || selectors.contains { matches(id, $0) } }
    }
}
