import Foundation
import VerificationEngine
import VerificationModel

private struct Field: CodingKey {
    let stringValue: String
    init(stringValue: String) { self.stringValue = stringValue }
    var intValue: Int? { nil }
    init?(intValue: Int) { return nil }
}

extension Decoder {
    /// Authoring mistakes should point at the field instead of falling back to a default.
    func graphFields<Key: CodingKey>(_ keys: Key.Type) throws -> KeyedDecodingContainer<Key> {
        let fields = try container(keyedBy: Field.self)
        for field in fields.allKeys where Key(stringValue: field.stringValue) == nil {
            throw DecodingError.dataCorrupted(.init(codingPath: codingPath + [field], debugDescription: "unknown field '\(field.stringValue)'"))
        }
        return try container(keyedBy: keys)
    }
}

/// A JSON integer chooses a fixed value. Two ordered integers define an inclusive interval.
struct IntegerInterval: Decodable {
    let range: ClosedRange<Int>

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let fixed = try? value.decode(Int.self) {
            range = fixed ... fixed
        } else if let pair = try? value.decode([Int].self), pair.count == 2, pair[0] <= pair[1] {
            range = pair[0] ... pair[1]
        } else {
            throw DecodingError.dataCorruptedError(in: value, debugDescription: "Expected an integer or [minimum, maximum] in ascending order")
        }
    }
}

/// Named query fields in recipes and fixed examples map to the same worker parameter.
struct GraphQueryLimit {
    private let name: String
    let range: ClosedRange<Int>

    static func decode<Key: CodingKey>(from fields: KeyedDecodingContainer<Key>, allowsRange: Bool) throws -> Self? {
        let keys = fields.allKeys.filter { GraphInputProfile.Parameter(rawValue: $0.stringValue) != nil }.sorted { $0.stringValue < $1.stringValue }
        guard let key = keys.first else { return nil }
        guard keys.count == 1 else {
            throw DecodingError.dataCorruptedError(
                forKey: key,
                in: fields,
                debugDescription: "Choose just one of these query limits: \(keys.map(\.stringValue).joined(separator: ", "))"
            )
        }
        let range: ClosedRange<Int>
        if allowsRange {
            range = try fields.decode(IntegerInterval.self, forKey: key).range
        } else {
            let value = try fields.decode(Int.self, forKey: key)
            range = value ... value
        }
        return Self(name: key.stringValue, range: range)
    }

    func validate(for operation: GraphOperation) throws {
        guard name == "parameter" || name == operation.profile.parameter.rawValue else {
            throw Usage("\(operation.id) does not use \(name)")
        }
        let maximum = operation.profile.parameterIsProbability ? 4 : 32
        guard range.lowerBound >= 0 && range.upperBound <= maximum else {
            throw Usage("\(name) must be within 0...\(maximum) for \(operation.id)")
        }
    }
}
