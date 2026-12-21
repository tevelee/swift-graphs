#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    /// A property value as a file stores it.
    enum SerializedValue {
        /// A value in a format without types, such as GraphML or DOT.
        case text(String)
        /// An object returned by `JSONSerialization`.
        case json(Any)

        /// The value that `property` had when it was written.
        ///
        /// - Throws: ``SerializationError/unsupportedPropertyType(_:)`` when the type of the value has no way to be read,
        ///   and ``SerializationError/invalidFormat(_:)`` when the stored value does not fit it.
        func value<Property: GraphProperty>(of property: Property.Type) throws -> Property.Value {
            if case .text(let text) = self, let value = Self.parse(text, as: Property.Value.self) { return value }
            guard let type = Property.Value.self as? any Decodable.Type else {
                throw SerializationError.unsupportedPropertyType("\(property)")
            }
            do {
                let decoded: Any
                switch self {
                    case .json(let object):
                        decoded = try Self.decode(type, from: object)
                    case .text(let text):
                        // Types such as UUID and URL, and enums named like their raw values, are coded as their text.
                        decoded = try Self.decode(type, from: text)
                }
                if let value = decoded as? Property.Value { return value }
            } catch {
                throw SerializationError.invalidFormat("property '\(Property.serializedName)' cannot be read as \(Property.Value.self): \(error)")
            }
            throw SerializationError.unsupportedPropertyType("\(property)")
        }

        private static func decode<Value: Decodable>(_ type: Value.Type, from object: Any) throws -> Any {
            let data = try JSONSerialization.data(withJSONObject: object, options: .fragmentsAllowed)
            return try JSONDecoder().decode(type, from: data)
        }

        /// Parses text written by string interpolation, for types that can be created from their description.
        private static func parse<Value>(_ text: String, as type: Value.Type) -> Value? {
            let wrapped = (type as? any OptionalValue.Type)?.wrappedType ?? type
            guard let parseable = wrapped as? any LosslessStringConvertible.Type else { return nil }
            // Casting a failed parse to an optional property would turn it into a successful nil.
            guard let parsed = parseable.init(text) ?? parseable.init(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
            return parsed as? Value
        }
    }

    extension VertexProperties {
        /// Sets each of `properties` that has a value in `values`, which are looked up by name.
        mutating func read(
            _ properties: [any GraphProperty.Type],
            from values: [String: SerializedValue],
            defaults: [String: SerializedValue] = [:]
        ) throws {
            guard !values.isEmpty || !defaults.isEmpty else { return }
            for case let property as any VertexProperty.Type in properties {
                let name = property.serializedName
                if let value = values[name] ?? defaults[name] { try read(property, from: value) }
            }
        }

        private mutating func read<Property: VertexProperty>(_ property: Property.Type, from value: SerializedValue) throws {
            self[property] = try value.value(of: property)
        }
    }

    extension EdgeProperties {
        /// Sets each of `properties` that has a value in `values`, which are looked up by name.
        mutating func read(
            _ properties: [any GraphProperty.Type],
            from values: [String: SerializedValue],
            defaults: [String: SerializedValue] = [:]
        ) throws {
            guard !values.isEmpty || !defaults.isEmpty else { return }
            for case let property as any EdgeProperty.Type in properties {
                let name = property.serializedName
                if let value = values[name] ?? defaults[name] { try read(property, from: value) }
            }
        }

        private mutating func read<Property: EdgeProperty>(_ property: Property.Type, from value: SerializedValue) throws {
            self[property] = try value.value(of: property)
        }
    }
#endif
