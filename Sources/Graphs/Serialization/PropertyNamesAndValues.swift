#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    extension GraphProperty {
        /// The name that identifies the property in a file.
        static var serializedName: String {
            (self as Any.Type as? any SerializableProperty.Type)?.name ?? "\(self)"
        }
    }

    /// JSON objects and DOT attribute lists can hold only one value per name.
    /// Resolve names once per export, keeping vertex and edge selections independent.
    struct NamedProperties<Property> {
        private var fields: [(name: String, property: Property)] = []

        init(
            _ types: [any GraphProperty.Type],
            domain: String,
            reservedName: String? = nil,
            select: (any GraphProperty.Type) -> Property?
        ) throws {
            var seen: Set<ObjectIdentifier> = []
            var names = Set([reservedName].compactMap { $0 })
            for type in types {
                guard let property = select(type), seen.insert(ObjectIdentifier(type)).inserted else { continue }
                let name = type.serializedName
                guard names.insert(name).inserted else {
                    throw SerializationError.invalidFormat("duplicate \(domain) property name '\(name)'")
                }
                fields.append((name, property))
            }
        }

        // Specialize the property access and encoding closures in each writer.
        @inline(__always)
        func values<Properties, Value>(
            from source: @autoclosure () -> Properties,
            encode: (Properties, Property) throws -> Value?
        ) rethrows -> [String: Value] {
            guard !fields.isEmpty else { return [:] }
            let properties = source()
            var result: [String: Value] = [:]
            result.reserveCapacity(fields.count)
            for field in fields {
                result[field.name] = try encode(properties, field.property)
            }
            return result
        }
    }

    /// `value` as it appears in a format that stores text, or `nil` for an optional without a value.
    func serializedText(of value: Any) -> String? {
        guard let optional = value as? any OptionalValue else { return "\(value)" }
        return optional.wrappedValue.flatMap(serializedText)
    }

    /// Lets an optional be recognized when only its dynamic type is known.
    protocol OptionalValue {
        static var wrappedType: Any.Type { get }
        /// The optional without a value.
        static var missing: Any { get }
        var wrappedValue: Any? { get }
    }

    extension Optional: OptionalValue {
        static var wrappedType: Any.Type { Wrapped.self }
        static var missing: Any { Self.none as Any }
        var wrappedValue: Any? { self }
    }
#endif
