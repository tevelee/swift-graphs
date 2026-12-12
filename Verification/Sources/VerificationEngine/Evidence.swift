import Foundation

package enum JSON: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case integer(Int)
    case unsigned(UInt64)
    case number(Double)
    case string(String)
    case array([JSON])
    case object([String: JSON])

    package init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let x = try? c.decode(Bool.self) {
            self = .bool(x)
        } else if let x = try? c.decode(Int.self) {
            self = .integer(x)
        } else if let x = try? c.decode(UInt64.self) {
            self = .unsigned(x)
        } else if let x = try? c.decode(Double.self) {
            self = .number(x)
        } else if let x = try? c.decode(String.self) {
            self = .string(x)
        } else if let x = try? c.decode([JSON].self) {
            self = .array(x)
        } else {
            self = .object(try c.decode([String: JSON].self))
        }
    }

    package func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
            case .null: try c.encodeNil()
            case .bool(let x): try c.encode(x)
            case .integer(let x): try c.encode(x)
            case .unsigned(let x): try c.encode(x)
            case .number(let x): try c.encode(x)
            case .string(let x): try c.encode(x)
            case .array(let x): try c.encode(x)
            case .object(let x): try c.encode(x)
        }
    }

    package func decode<T: Decodable>(_ type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: encoded(self))
    }

    package init(encoding value: some Encodable) throws {
        self = try JSONDecoder().decode(Self.self, from: encoded(value))
    }

    package var text: String { String(decoding: (try? encoded(self)) ?? Data(), as: UTF8.self) }
}

package func encoded(_ value: some Encodable, pretty: Bool = false) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(value)
}

package func json(_ value: some Encodable) -> JSON {
    do { return try JSONDecoder().decode(JSON.self, from: encoded(value)) } catch { return .string(String(describing: value)) }
}

package struct Issue: Error, Codable, Equatable {
    package let rule: String
    package let expected: JSON
    package let actual: JSON
    package var witness: [String: JSON] = [:]
    package var context: [String: JSON] = [:]
    package var checker: String? = nil
    package var process = false

    package init(
        rule: String,
        expected: JSON,
        actual: JSON,
        witness: [String: JSON] = [:],
        context: [String: JSON] = [:],
        checker: String? = nil,
        process: Bool = false
    ) {
        self.rule = rule
        self.expected = expected
        self.actual = actual
        self.witness = witness
        self.context = context
        self.checker = checker
        self.process = process
    }

}

package func require(
    _ condition: Bool,
    _ rule: String,
    _ expected: @autoclosure () -> some Encodable,
    _ actual: @autoclosure () -> some Encodable,
    _ witness: @autoclosure () -> [String: JSON] = [:],
    context: [String: JSON] = [:],
    file: String = #filePath,
    line: Int = #line
) throws {
    if !condition {
        throw Issue(
            rule: rule,
            expected: json(expected()),
            actual: json(actual()),
            witness: witness(),
            context: context,
            checker: "\(file):\(line)"
        )
    }
}

package struct Record: Codable {
    package var version = 1
    package let operation: String
    package let input: JSON
    package let replayFallback: String?
    package var seed: UInt64? = nil
    package var failure: String? = nil
    package var output: JSON? = nil

    package init(operation: String, input: JSON, replayFallback: String? = nil, seed: UInt64? = nil, failure: String? = nil, output: JSON? = nil) {
        self.operation = operation
        self.input = input
        self.replayFallback = replayFallback
        self.seed = seed
        self.failure = failure
        self.output = output
    }

}

extension Record {
    package init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        version = try fields.decode(Int.self, forKey: .version)
        operation = try fields.decode(String.self, forKey: .operation)
        input = try fields.decode(JSON.self, forKey: .input)
        replayFallback = try fields.decodeIfPresent(String.self, forKey: .replayFallback)
        seed = try fields.decodeIfPresent(UInt64.self, forKey: .seed)
        failure = try fields.decodeIfPresent(String.self, forKey: .failure)
        // A returned JSON null (e.g. no path) is evidence. A failed process has no output field.
        output = fields.contains(.output) ? try fields.decode(JSON.self, forKey: .output) : nil
    }
}

package struct NamedCase: Codable {
    package let name: String
    package let record: Record

    package init(name: String, record: Record) {
        self.name = name
        self.record = record
    }
}

/// One document can declare fixed inputs and new scenarios for generated inputs.
package struct VerificationSuite {
    package let cases: [NamedCase]
    package let scenarios: [VerificationScenario]

    package init(cases: [NamedCase] = [], scenarios: [VerificationScenario] = []) {
        self.cases = cases
        self.scenarios = scenarios
    }

    package static func record(from data: Data) throws -> Self {
        let record = try JSONDecoder().decode(Record.self, from: data)
        return Self(cases: [NamedCase(name: "", record: record)])
    }
}

package struct Usage: Error, CustomStringConvertible {
    package let description: String
    package init(_ message: String) { description = message }
}
