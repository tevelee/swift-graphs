import VerificationEngine
import VerificationModel

/// Composes the graph setup, reference contract, reduction and reporting for each registered operation.
package func graphScenarios(custom: [VerificationScenario] = []) -> [VerificationScenario] {
    let customIDs = Set(custom.map(\.id))
    let standard =
        GraphOperation.all.map { $0.scenario() } + NeighborhoodQuery.allCases.map(\.scenario) + EditBackend.allCases.map(\.scenario)
        + GraphProduct.allCases.map(\.scenario) + [FamilyQuery.scenario]
    return standard.filter { !customIDs.contains($0.id) } + custom
}

extension GraphOperation {
    /// Reuses this algorithm's setup and oracle with an optional alternate input profile.
    package func scenario(
        id: String? = nil,
        profile: GraphInputProfile? = nil,
        check: ((Input, JSON) throws -> Void)? = nil
    ) -> VerificationScenario {
        scenario(id: id, check: check, discovery: profile == nil ? graphDiscovery : nil) { $0.graph(profile ?? self.profile) }
    }

    /// Reuses the worker, validation, checks and reducer for a custom input generator or fixed fixture.
    package func scenario(
        id scenarioID: String? = nil,
        check: ((Input, JSON) throws -> Void)? = nil,
        discovery: Discovery<Input>? = nil,
        generate: @escaping (inout Generator) throws -> Input
    ) -> VerificationScenario {
        VerificationScenario(
            scenarioID ?? id,
            input: Input.self,
            workerOperation: id,
            generate: generate,
            discovery: discovery,
            validate: { try $0.validate(for: self) },
            check: check ?? self.check,
            simplify: { try simplifyValues(self, $0, $1, evaluate: $2) },
            reduce: { try reduce(self, $0, $1, evaluate: $2) },
            metrics: { ["vertices": $0.count, "edges": $0.edges.count] },
            present: { graphPresentation(self, $0, $1, root: $2) }
        )
    }

    func check(_ input: Input, output: JSON) throws {
        switch lane {
            case .analysis where family == "orderedColoring": try checkOrderedColoring(input, strategy, output.decode(OrderedColoring.self))
            case .relations: try checkPathRelation(input, strategy, output)
            case .paths: try checkPaths(input, self, output)
            case .search: try checkSearch(input, family, strategy, output)
            case .analysis where family == "weightedCommunities": try checkWeightedCommunities(input, strategy, output.decode(WeightedCommunities.self))
            case .networks: try checkNetworks(input, family, strategy, output)
            case .quotients: try checkQuotient(input, strategy, output.decode(QuotientObservation.self))
            case .analysis: try checkAnalysis(input, family, strategy, output)
        }
    }
}

extension Issue {
    var pair: [Int]? {
        guard let value = context["pair"] else { return nil }
        return try? value.decode([Int].self)
    }
}

/// A failing ordered pair follows its original vertices when the graph is reduced.
func require(
    _ condition: Bool,
    _ rule: String,
    _ expected: @autoclosure () -> some Encodable,
    _ actual: @autoclosure () -> some Encodable,
    _ witness: @autoclosure () -> [String: JSON] = [:],
    pair: [Int],
    file: String = #filePath,
    line: Int = #line
) throws {
    guard !condition else { return }
    try VerificationEngine.require(false, rule, expected(), actual(), witness(), context: ["pair": json(pair)], file: file, line: line)
}
