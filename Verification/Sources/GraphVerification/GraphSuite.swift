import Foundation
import VerificationEngine
import VerificationModel

import struct GraphChecks.PathExample

/// A human-authored suite shares its examples and generation recipes across algorithms.
package struct GraphSuite: Decodable {
    private struct Example: Decodable {
        let name: String
        let graph: GraphExample

        enum CodingKeys: String, CodingKey { case name, graph }
        init(from decoder: Decoder) throws {
            let fields = try decoder.graphFields(CodingKeys.self)
            name = try fields.decode(String.self, forKey: .name)
            graph = try fields.decode(GraphExample.self, forKey: .graph)
        }
    }

    private struct Distribution: Decodable {
        let id: String
        let generate: GraphRecipe

        enum CodingKeys: String, CodingKey { case id, generate }
        init(from decoder: Decoder) throws {
            let fields = try decoder.graphFields(CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            generate = try fields.decode(GraphRecipe.self, forKey: .generate)
        }
    }

    private enum Regressions: String, Decodable { case shortestPaths = "shortest-paths" }

    private let regressions: Regressions?
    private let algorithms: [String]
    private let cases: [Example]
    private let generators: [Distribution]

    private enum CodingKeys: String, CodingKey { case algorithms, cases, generators, regressions }

    package init(from decoder: Decoder) throws {
        let fields = try decoder.graphFields(CodingKeys.self)
        regressions = try fields.decodeIfPresent(Regressions.self, forKey: .regressions)
        algorithms = try fields.decode([String].self, forKey: .algorithms)
        cases = try fields.decodeIfPresent([Example].self, forKey: .cases) ?? []
        generators = try fields.decodeIfPresent([Distribution].self, forKey: .generators) ?? []
    }

    private func compile(catalog: [GraphOperation], registry: ScenarioRegistry) throws -> VerificationSuite {
        guard !algorithms.isEmpty, Set(algorithms).count == algorithms.count else { throw Usage("list each algorithm once and include at least one") }
        guard regressions != nil || !cases.isEmpty || !generators.isEmpty else { throw Usage("a graph suite needs at least one case or generator") }
        guard Set(cases.map(\.name)).count == cases.count else { throw Usage("case names must be unique within a suite") }
        guard Set(generators.map(\.id)).count == generators.count else { throw Usage("generator IDs must be unique within a suite") }
        let operations = try algorithms.map { id in
            guard let operation = catalog.first(where: { $0.id == id }) else { throw Usage("unknown graph algorithm '\(id)'") }
            guard let scenario = registry[id] else { throw Usage("missing verification scenario for \(id)") }
            return (operation, scenario)
        }
        var records = try cases.flatMap { example in
            guard !example.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Usage("a case needs a name") }
            return try operations.map { operation, _ in
                do {
                    let input = try example.graph.materialize(for: operation)
                    return try NamedCase(name: example.name, record: Record(operation: operation.id, input: JSON(encoding: input)))
                } catch { throw Usage("case '\(example.name)' for \(operation.id): \(error)") }
            }
        }
        if regressions == .shortestPaths {
            for example in PathExample.regressions {
                guard !cases.contains(where: { $0.name == example.name }) else { throw Usage("duplicate regression name") }
                for (operation, _) in operations {
                    guard operation.family == "path" else { throw Usage("shortest-path regressions require a path operation") }
                    let input = Input(
                        count: example.graph.vertexCount,
                        edges: example.graph.arcs,
                        order: Array(example.graph.vertices),
                        source: example.source,
                        target: example.target,
                        parameter: 0
                    )
                    try input.validate(for: operation)
                    records.append(try NamedCase(name: example.name, record: Record(operation: operation.id, input: JSON(encoding: input))))
                }
            }
        }
        let scenarios = try generators.flatMap { distribution in
            guard !distribution.id.isEmpty, distribution.id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else {
                throw Usage("generator ID '\(distribution.id)' must use letters, digits, hyphens or underscores")
            }
            return try operations.map { operation, base in
                do {
                    return try base.varyingInputs(id: operation.id + "/" + distribution.id, generate: distribution.generate.generator(for: operation))
                } catch { throw Usage("generator '\(distribution.id)' for \(operation.id): \(error)") }
            }
        }
        return VerificationSuite(cases: records, scenarios: scenarios)
    }

    private enum Document: Decodable {
        case suite(GraphSuite)
        case replay(Record)

        private enum Keys: String, CodingKey { case algorithms, operation, version }
        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: Keys.self)
            if !fields.contains(.algorithms) && (fields.contains(.operation) || fields.contains(.version)) {
                self = .replay(try Record(from: decoder))
            } else {
                self = .suite(try GraphSuite(from: decoder))
            }
        }
    }

    package static func load(from data: Data, catalog: [GraphOperation] = GraphOperation.all, registry: ScenarioRegistry) throws -> VerificationSuite {
        do {
            switch try JSONDecoder().decode(Document.self, from: data) {
                case .suite(let suite): return try suite.compile(catalog: catalog, registry: registry)
                case .replay(let record): return VerificationSuite(cases: [NamedCase(name: "", record: record)])
            }
        } catch let error as DecodingError {
            let context: DecodingError.Context
            let path: [any CodingKey]
            switch error {
                case .keyNotFound(let key, let c):
                    context = c
                    path = c.codingPath + [key]
                case .typeMismatch(_, let c), .valueNotFound(_, let c), .dataCorrupted(let c):
                    context = c
                    path = c.codingPath
                @unknown default: throw error
            }
            let field = path.reduce("") { prefix, key in
                if let index = key.intValue { return "\(prefix)[\(index)]" }
                return prefix.isEmpty ? key.stringValue : "\(prefix).\(key.stringValue)"
            }
            throw Usage((field.isEmpty ? "" : field + ": ") + context.debugDescription)
        }
    }
}
