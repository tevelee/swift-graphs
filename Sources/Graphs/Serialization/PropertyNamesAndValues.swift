#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    extension GraphProperty {
        /// The name that identifies the property in a file.
        static var serializedName: String {
            (self as Any.Type as? any SerializableProperty.Type)?.name ?? "\(self)"
        }
    }

    /// Resolve each selected type once per domain. Readers can give the same
    /// value to several properties, but writers need one value per name.
    struct NamedProperties<Property> {
        private(set) var fields: [(name: String, property: Property)] = []

        init(_ types: [any GraphProperty.Type], select: (any GraphProperty.Type) -> Property?) {
            self.init(types, select: select, validate: { _ in })
        }

        init(
            _ types: [any GraphProperty.Type],
            domain: String,
            reservedName: String? = nil,
            select: (any GraphProperty.Type) -> Property?
        ) throws {
            var names = Set([reservedName].compactMap { $0 })
            try self.init(types, select: select) { name in
                guard names.insert(name).inserted else {
                    throw SerializationError.invalidFormat("duplicate \(domain) property name '\(name)'")
                }
            }
        }

        private init(
            _ types: [any GraphProperty.Type],
            select: (any GraphProperty.Type) -> Property?,
            validate: (String) throws -> Void
        ) rethrows {
            var seen: Set<ObjectIdentifier> = []
            for type in types {
                guard let property = select(type), seen.insert(ObjectIdentifier(type)).inserted else { continue }
                let name = type.serializedName
                try validate(name)
                fields.append((name, property))
            }
        }

        func matches(in values: [String: SerializedValue]) -> some Sequence<(Property, SerializedValue)> {
            fields.lazy.compactMap { field in
                values[field.name].map { (field.property, $0) }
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
