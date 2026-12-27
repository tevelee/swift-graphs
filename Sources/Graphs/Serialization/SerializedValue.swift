#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    /// Only native strings may bypass custom Codable implementations and Foundation bridging.
    func isJSONString(_ type: Any.Type) -> Bool {
        if type is String.Type { return true }
        return type is String?.Type
    }

    /// A property value, or a value that the graph itself stores, as a file holds it.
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
            try value(as: Property.Value.self, typeName: "\(property)", subject: "property '\(Property.serializedName)'")
        }

        /// The value that a graph stored on `element` when it was written. Nothing needs to be saved for `NoValue` or `Void`,
        /// and formats that store text leave out optional values that are `nil`.
        ///
        /// - Throws: Like ``value(of:)``, and ``SerializationError/invalidFormat(_:)`` when a value is missing.
        static func stored<Value>(_ stored: Self?, as type: Value.Type, on element: @autoclosure () -> String) throws -> Value {
            if type == NoValue.self, let value = NoValue() as? Value { return value }
            if type == Void.self, let void = () as? Value { return void }
            if let stored {
                return try stored.value(as: type, typeName: "\(type)", subject: "the value of the \(element())")
            }
            if let optional = type as? any OptionalValue.Type, let missing = optional.missing as? Value { return missing }
            throw SerializationError.invalidFormat("the \(element()) has no value")
        }

        // Errors name an unreadable type by `typeName`, and a stored value that does not fit by `subject`.
        private func value<Value>(
            as _: Value.Type,
            typeName: @autoclosure () -> String,
            subject: @autoclosure () -> String
        ) throws -> Value {
            if case .text(let text) = self, let value = try Self.parse(text, as: Value.self, subject: subject()) { return value }
            // JSONSerialization already unescaped the string. Leave null and type mismatches to JSONDecoder.
            if case .json(let object) = self, isJSONString(Value.self), let value = object as? Value { return value }
            guard let type = Value.self as? any Decodable.Type else {
                throw SerializationError.unsupportedPropertyType(typeName())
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
                if let value = decoded as? Value { return value }
            } catch {
                throw SerializationError.invalidFormat("\(subject()) cannot be read as \(Value.self): \(error)")
            }
            throw SerializationError.unsupportedPropertyType(typeName())
        }

        private static func decode<Value: Decodable>(_ type: Value.Type, from object: Any) throws -> Any {
            let data = try JSONSerialization.data(withJSONObject: object, options: .fragmentsAllowed)
            return try JSONDecoder().decode(type, from: data)
        }

        /// Parses text written by string interpolation, for types that can be created from their description.
        private static func parse<Value>(_ text: String, as type: Value.Type, subject: @autoclosure () -> String) throws -> Value? {
            let wrapped = (type as? any OptionalValue.Type)?.wrappedType ?? type
            guard let parseable = wrapped as? any LosslessStringConvertible.Type else { return nil }
            // Casting a failed parse to an optional property would turn it into a successful nil.
            guard let parsed = parseable.init(text) ?? parseable.init(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                // A custom decoder can accept another spelling before we reject the value.
                if type is any Decodable.Type { return nil }
                throw SerializationError.invalidFormat("\(subject()) cannot be read as \(type)")
            }
            return parsed as? Value
        }
    }

    extension MutablePropertyGraph {
        // Read the graph's defaults only after finding a match. Call the
        // setter once, after every selected field on this element decodes.
        mutating func readVertexProperties(
            _ matches: some Sequence<(any VertexProperty.Type, SerializedValue)>,
            for vertex: VertexDescriptor
        ) throws {
            var properties: VertexProperties?
            for (property, value) in matches {
                if properties == nil { properties = self[vertex] }
                try properties?.read(property, from: value)
            }
            if let properties { self[vertex] = properties }
        }

        mutating func readEdgeProperties(
            _ matches: some Sequence<(any EdgeProperty.Type, SerializedValue)>,
            for edge: EdgeDescriptor
        ) throws {
            var properties: EdgeProperties?
            for (property, value) in matches {
                if properties == nil { properties = self[edge] }
                try properties?.read(property, from: value)
            }
            if let properties { self[edge] = properties }
        }
    }

    extension VertexProperties {
        fileprivate mutating func read<Property: VertexProperty>(_ property: Property.Type, from value: SerializedValue) throws {
            self[property] = try value.value(of: property)
        }
    }

    extension EdgeProperties {
        fileprivate mutating func read<Property: EdgeProperty>(_ property: Property.Type, from value: SerializedValue) throws {
            self[property] = try value.value(of: property)
        }
    }
#endif
