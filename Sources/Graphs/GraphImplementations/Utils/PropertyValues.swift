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
enum PropertyValues {
    case empty
    // Most vertices and edges have a single property. Keeping its box out of an array saves
    // one allocation for each of them, so a graph takes less time to build and to free.
    case single(PropertyBox)
    // Searching a short list is quicker than hashing.
    case list(ContiguousArray<PropertyBox>)

    @inlinable
    init() {
        self = .empty
    }

    @inlinable
    func storedValue<P: GraphProperty>(for property: P.Type) -> P.Value? {
        switch self {
            case .empty:
                return nil
            case .single(let box):
                return (box as? StoredProperty<P>)?.value
            case .list(let boxes):
                for index in boxes.indices {
                    if let box = boxes[index] as? StoredProperty<P> { return box.value }
                }
                return nil
        }
    }

    /// Adds a box or replaces the one with the same property, which another graph may still read.
    @inlinable
    mutating func store<P: GraphProperty>(_ box: StoredProperty<P>) {
        switch self {
            case .empty:
                self = .single(box)
            case .single(let other):
                self = other is StoredProperty<P> ? .single(box) : .list([other, box])
            case .list(var boxes):
                // Give up the reference in `self`, or changing the list copies it.
                self = .empty
                if let index = boxes.firstIndex(where: { $0 is StoredProperty<P> }) {
                    boxes[index] = box
                } else {
                    boxes.append(box)
                }
                self = .list(boxes)
        }
    }

    /// The only reference to the box of a property, which starts with the default value.
    @inlinable
    mutating func uniqueBox<P: GraphProperty>(for property: P.Type) -> StoredProperty<P> {
        switch self {
            case .single(var box) where box is StoredProperty<P>:
                self = .empty
                let unique = Self.uniqueBox(in: &box, for: property)
                self = .single(unique)
                return unique
            case .list(var boxes):
                guard let index = boxes.firstIndex(where: { $0 is StoredProperty<P> }) else { break }
                self = .empty
                let unique = Self.uniqueBox(in: &boxes[index], for: property)
                self = .list(boxes)
                return unique
            default:
                break
        }
        let box = StoredProperty<P>(P.defaultValue)
        store(box)
        return box
    }

    /// Replaces the box in `slot` with a copy if another graph also refers to it.
    @inlinable
    static func uniqueBox<P: GraphProperty>(in slot: inout PropertyBox, for property: P.Type) -> StoredProperty<P> {
        // Check before a constant holds the box, because that is a second reference.
        if !isKnownUniquelyReferenced(&slot) {
            slot = StoredProperty<P>(unsafeDowncast(slot, to: StoredProperty<P>.self).value)
        }
        return unsafeDowncast(slot, to: StoredProperty<P>.self)
    }

    #if compiler(>=6.2)
        @inlinable
        subscript<P: GraphProperty>(property: P.Type) -> P.Value {
            set { store(StoredProperty<P>(newValue)) }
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
            set { store(StoredProperty<P>(newValue)) }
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
