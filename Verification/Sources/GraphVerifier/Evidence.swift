import Foundation
import VerificationModel

enum JSON: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case integer(Int)
    case number(Double)
    case string(String)
    case array([JSON])
    case object([String: JSON])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let x = try? c.decode(Bool.self) {
            self = .bool(x)
        } else if let x = try? c.decode(Int.self) {
            self = .integer(x)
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

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
            case .null: try c.encodeNil()
            case .bool(let x): try c.encode(x)
            case .integer(let x): try c.encode(x)
            case .number(let x): try c.encode(x)
            case .string(let x): try c.encode(x)
            case .array(let x): try c.encode(x)
            case .object(let x): try c.encode(x)
        }
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: encoded(self))
    }

    var text: String { String(decoding: (try? encoded(self)) ?? Data(), as: UTF8.self) }
}

func encoded(_ value: some Encodable, pretty: Bool = false) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(value)
}

func json(_ value: some Encodable) -> JSON {
    do { return try JSONDecoder().decode(JSON.self, from: encoded(value)) } catch { return .string(String(describing: value)) }
}

struct Issue: Error, Codable, Equatable {
    let rule: String
    let expected: JSON
    let actual: JSON
    var witness: [String: JSON] = [:]
    var pair: [Int]? = nil
    var checker: String? = nil
    var process = false
}

func require(
    _ condition: Bool,
    _ rule: String,
    _ expected: @autoclosure () -> some Encodable,
    _ actual: @autoclosure () -> some Encodable,
    _ witness: @autoclosure () -> [String: JSON] = [:],
    pair: [Int]? = nil,
    file: String = #fileID,
    line: Int = #line
) throws {
    if !condition {
        throw Issue(
            rule: rule,
            expected: json(expected()),
            actual: json(actual()),
            witness: witness(),
            pair: pair,
            checker: "Verification/Sources/\(file):\(line)"
        )
    }
}

struct Record: Codable {
    var version = 1
    let operation: String
    let input: Input
    var seed: UInt64? = nil
    var failure: String? = nil
    var output: JSON? = nil
}

extension Record {
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        version = try fields.decode(Int.self, forKey: .version)
        operation = try fields.decode(String.self, forKey: .operation)
        input = try fields.decode(Input.self, forKey: .input)
        seed = try fields.decodeIfPresent(UInt64.self, forKey: .seed)
        failure = try fields.decodeIfPresent(String.self, forKey: .failure)
        // A returned JSON null (e.g. no path) is evidence. A failed process has no output field.
        output = fields.contains(.output) ? try fields.decode(JSON.self, forKey: .output) : nil
    }
}

struct Usage: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

func violation(_ op: String, _ g: Input, _ output: JSON) -> Issue? {
    let parts = op.split(separator: "/").map(String.init)
    do {
        guard parts.count == 2, families[parts[0]]?.contains(parts[1]) == true else { throw Usage("unknown operation \(op)") }
        switch parts[0] {
            case "search", "traversal": try checkSearch(g, parts[0], parts[1], output)
            case "distance" where ["multiSourceHops", "bfsFiltered"].contains(parts[1]): try checkSearch(g, parts[0], parts[1], output)
            case "distance", "path", "paths": try checkPaths(g, parts[0], parts[1], output)
            case "components", "topology", "properties", "articulation", "forest", "cut", "flow", "matching":
                try checkNetworks(g, parts[0], parts[1], output)
            default: try checkAnalysis(g, parts[0], parts[1], output)
        }
        return nil
    } catch let issue as Issue { return issue } catch {
        return Issue(
            rule: "invalid output shape",
            expected: .string("a valid \(op) result"),
            actual: output,
            witness: ["decoding error": .string(String(describing: error))]
        )
    }
}
