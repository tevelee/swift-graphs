/// A container for vertex property values.
///
/// This type provides type-safe storage for vertex properties using a dynamic
/// property system. It allows storing different types of properties associated
/// with vertices in a single container.
public struct VertexPropertyValues: VertexProperties {
    @usableFromInline
    var storage = PropertyValues()

    // Swift 5.9–6.1 SIL crash: see DictionaryPropertyMap for details.
    /// Accesses the value of a specific vertex property.
    ///
    /// - Parameter property: The type of property to access
    /// - Returns: The current value of the property
    #if compiler(>=6.2)
        @inlinable
        public subscript<P: VertexProperty>(property: P.Type) -> P.Value {
            set { storage[property] = newValue }
            _read { yield storage[property] }
            _modify { yield &storage[property] }
        }
    #else
        @inlinable
        public subscript<P: VertexProperty>(property: P.Type) -> P.Value {
            get { storage[property] }
            set { storage[property] = newValue }
        }
    #endif

    @inlinable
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
    @usableFromInline
    var storage = PropertyValues()

    // Swift 5.9–6.1 SIL crash: see DictionaryPropertyMap for details.
    /// Accesses the value of a specific edge property.
    ///
    /// - Parameter property: The type of property to access
    /// - Returns: The current value of the property
    #if compiler(>=6.2)
        @inlinable
        public subscript<P: EdgeProperty>(property: P.Type) -> P.Value {
            set { storage[property] = newValue }
            _read { yield storage[property] }
            _modify { yield &storage[property] }
        }
    #else
        @inlinable
        public subscript<P: EdgeProperty>(property: P.Type) -> P.Value {
            get { storage[property] }
            set { storage[property] = newValue }
        }
    #endif

    @inlinable
    func storedValue<P: EdgeProperty>(for property: P.Type) -> P.Value? {
        storage.storedValue(for: property)
    }

    /// Creates a new empty edge property values container.
    @inlinable
    public init() {}
}

/// The stored value of one property.
///
/// The type of the box identifies the property, so finding a value takes neither hashing nor a cast from `Any`.
@usableFromInline
class PropertyBox {
    @usableFromInline
    init() {}
}

@usableFromInline
final class StoredProperty<Property: GraphProperty>: PropertyBox {
    @usableFromInline
    var value: Property.Value

    @usableFromInline
    init(_ value: Property.Value) {
        self.value = value
    }
}

@usableFromInline
struct PropertyValues {
    // A vertex or an edge has few properties. Searching a short list is quicker than hashing.
    @usableFromInline
    var boxes: [PropertyBox] = []

    @inlinable
    init() {}

    @inlinable
    func storedValue<P: GraphProperty>(for property: P.Type) -> P.Value? {
        for index in boxes.indices {
            if let box = boxes[index] as? StoredProperty<P> { return box.value }
        }
        return nil
    }

    @inlinable
    mutating func store<P: GraphProperty>(_ value: P.Value, for property: P.Type) {
        guard let index = boxes.firstIndex(where: { $0 is StoredProperty<P> }) else {
            boxes.append(StoredProperty<P>(value))
            return
        }
        // Another copy of the graph may still read the old box.
        boxes[index] = StoredProperty<P>(value)
    }

    /// The only reference to the box of a property, which starts with the default value.
    @inlinable
    mutating func uniqueBox<P: GraphProperty>(for property: P.Type) -> StoredProperty<P> {
        for index in boxes.indices {
            guard let box = boxes[index] as? StoredProperty<P> else { continue }
            if isKnownUniquelyReferenced(&boxes[index]) { return box }
            let copy = StoredProperty<P>(box.value)
            boxes[index] = copy
            return copy
        }
        let box = StoredProperty<P>(P.defaultValue)
        boxes.append(box)
        return box
    }

    #if compiler(>=6.2)
        @inlinable
        subscript<P: GraphProperty>(property: P.Type) -> P.Value {
            set { store(newValue, for: property) }
            _read {
                if let value = storedValue(for: property) {
                    yield value
                } else {
                    yield P.defaultValue
                }
            }
            // Yield the stored value directly so a collection can reuse its buffer.
            _modify { yield &uniqueBox(for: property).value }
        }
    #else
        @inlinable
        subscript<P: GraphProperty>(property: P.Type) -> P.Value {
            get { storedValue(for: property) ?? P.defaultValue }
            set { store(newValue, for: property) }
        }
    #endif
}

#if compiler(>=6.2)
    // A box changes only while a single property store refers to it.
    extension PropertyBox: @unchecked Sendable {}
    extension StoredProperty: @unchecked Sendable {}
    extension PropertyValues: Sendable {}
    extension VertexPropertyValues: Sendable {}
    extension EdgePropertyValues: Sendable {}
#endif
