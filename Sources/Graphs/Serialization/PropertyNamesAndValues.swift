#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    extension GraphProperty {
        /// The name that identifies the property in a file.
        static var serializedName: String {
            (self as Any.Type as? any SerializableProperty.Type)?.name ?? "\(self)"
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
        var wrappedValue: Any? { get }
    }

    extension Optional: OptionalValue {
        static var wrappedType: Any.Type { Wrapped.self }
        var wrappedValue: Any? { self }
    }
#endif
