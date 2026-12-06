/// A container for vertex property values.
///
/// This type provides type-safe storage for vertex properties using a dynamic
/// property system. It allows storing different types of properties associated
/// with vertices in a single container.
public struct VertexPropertyValues: VertexProperties {
    private var storage = PropertyValues()

    // Swift 5.9–6.1 SIL crash: see DictionaryPropertyMap for details.
    /// Accesses the value of a specific vertex property.
    ///
    /// - Parameter property: The type of property to access
    /// - Returns: The current value of the property
    #if compiler(>=6.2)
        public subscript<P: VertexProperty>(property: P.Type) -> P.Value {
            set { storage[property] = newValue }
            _read { yield storage[property] }
            _modify {
                var value: P.Value = storage[property]
                defer { storage[property] = value }
                yield &value
            }
        }
    #else
        public subscript<P: VertexProperty>(property: P.Type) -> P.Value {
            get { storage[property] }
            set { storage[property] = newValue }
        }
    #endif

    @usableFromInline
    func storedValue<P: VertexProperty>(for property: P.Type) -> P.Value? {
        storage.storedValue(for: property)
    }

    /// Creates a new empty vertex property values container.
    @inlinable
    public init() {}
}

/// A container for edge property values.
///
/// This type provides type-safe storage for edge properties using a dynamic
/// property system. It allows storing different types of properties associated
/// with edges in a single container.
public struct EdgePropertyValues: EdgeProperties {
    private var storage = PropertyValues()

    // Swift 5.9–6.1 SIL crash: see DictionaryPropertyMap for details.
    /// Accesses the value of a specific edge property.
    ///
    /// - Parameter property: The type of property to access
    /// - Returns: The current value of the property
    #if compiler(>=6.2)
        public subscript<P: EdgeProperty>(property: P.Type) -> P.Value {
            set { storage[property] = newValue }
            _read { yield storage[property] }
            _modify {
                var value: P.Value = storage[property]
                defer { storage[property] = value }
                yield &value
            }
        }
    #else
        public subscript<P: EdgeProperty>(property: P.Type) -> P.Value {
            get { storage[property] }
            set { storage[property] = newValue }
        }
    #endif

    @usableFromInline
    func storedValue<P: EdgeProperty>(for property: P.Type) -> P.Value? {
        storage.storedValue(for: property)
    }

    /// Creates a new empty edge property values container.
    @inlinable
    public init() {}
}

#if compiler(>=6.2)
    private struct PropertyValues: Sendable {
        private var storage: [ObjectIdentifier: any Sendable] = [:]

        subscript<P: GraphProperty>(property: P.Type) -> P.Value {
            set { storage[ObjectIdentifier(property)] = newValue }
            _read {
                if let value = storedValue(for: property) {
                    yield value
                } else {
                    yield P.defaultValue
                }
            }
            _modify {
                let key = ObjectIdentifier(property)
                var value = storedValue(for: property) ?? P.defaultValue
                defer { storage[key] = value }
                yield &value
            }
        }
    }
    extension VertexPropertyValues: Sendable {}
    extension EdgePropertyValues: Sendable {}
#else
    private struct PropertyValues {
        private var storage: [ObjectIdentifier: Any] = [:]

        subscript<P: GraphProperty>(property: P.Type) -> P.Value {
            get {
                storedValue(for: property) ?? P.defaultValue
            }
            set {
                storage[ObjectIdentifier(property)] = newValue
            }
        }
    }
#endif

extension PropertyValues {
    func storedValue<P: GraphProperty>(for property: P.Type) -> P.Value? {
        guard let value = storage[ObjectIdentifier(property)] else { return nil }
        return value as? P.Value
    }
}
