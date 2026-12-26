import OrderedCollections

/// An ordered collection that holds each element once, with constant-time membership checks.
///
/// Graphs return their vertices and edges in this type when they already keep them in a set.
/// Copies share storage until one changes, so a result stays valid after the graph is edited.
///
/// ```swift
/// let cities = roads.vertices()
/// if let position = cities.firstIndex(of: "Rome") {
///     print(cities[position])
/// }
/// ```
public struct UniqueElements<Element: Hashable> {
    // Swift Collections supplies the hash table. Keep its types out of public signatures,
    // so a new major version of that package does not require one here.
    @usableFromInline
    enum Storage {
        case hashed(OrderedSet<Element>)
        /// Descriptors in the order of creation. Each is a ``SerialDescriptor``.
        case serial([Element])
    }

    @usableFromInline let storage: Storage

    @inlinable
    init(_ elements: OrderedSet<Element>) {
        storage = .hashed(elements)
    }

    @inlinable
    init(serial elements: [Element]) where Element: SerialDescriptor {
        storage = .serial(elements)
    }

    /// The elements as an array. Reading it copies nothing.
    @inlinable public var elements: [Element] {
        switch storage {
            case .hashed(let set): set.elements
            case .serial(let elements): elements
        }
    }

    /// The elements with a hash table, for set algebra and changes.
    /// - Complexity: O(1), or O(n) expected time for n descriptors in the order of creation.
    @inlinable var orderedSet: OrderedSet<Element> {
        switch storage {
            case .hashed(let set): set
            case .serial(let elements): OrderedSet(uncheckedUniqueElements: elements)
        }
    }

    /// Keeps the first occurrence of each element.
    /// - Complexity: O(n) expected time for n elements, or O(1) if they already are `UniqueElements`.
    @inlinable
    public init(_ elements: some Sequence<Element>) {
        self = elements as? Self ?? Self(OrderedSet(elements))
    }

    /// Whether the collection holds the element.
    /// - Complexity: O(1) expected time. In a list from an ``AdjacencyList``, O(log *k*) after *k* removals.
    @inlinable
    public func contains(_ element: Element) -> Bool {
        firstIndex(of: element) != nil
    }

    /// The position of the element, or `nil` if it is absent.
    /// - Complexity: O(1) expected time. In a list from an ``AdjacencyList``, O(log *k*) after *k* removals.
    @inlinable
    public func firstIndex(of element: Element) -> Int? {
        switch storage {
            case .hashed(let set): set.firstIndex(of: element)
            case .serial(let elements):
                elements.position(ofSerialNumber: unsafeBitCast(element, to: Int.self)) { unsafeBitCast($0, to: Int.self) }
        }
    }

    /// The position of the element, or `nil` if it is absent. An element occurs at most once.
    /// - Complexity: O(1) expected time. In a list from an ``AdjacencyList``, O(log *k*) after *k* removals.
    @inlinable
    public func lastIndex(of element: Element) -> Int? {
        firstIndex(of: element)
    }
}

extension UniqueElements: RandomAccessCollection {
    @inlinable public var startIndex: Int { 0 }
    @inlinable public var endIndex: Int { elements.count }
    @inlinable public subscript(position: Int) -> Element { elements[position] }

    @inlinable
    public func makeIterator() -> IndexingIterator<[Element]> {
        elements.makeIterator()
    }

    @inlinable
    public func withContiguousStorageIfAvailable<Result>(_ body: (UnsafeBufferPointer<Element>) throws -> Result) rethrows -> Result? {
        try elements.withContiguousStorageIfAvailable(body)
    }
}

// The standard library asks a collection for these shortcuts. Without them, `Array(vertices())`
// copies the elements, and generic code compares them one by one instead of using the hash table.
extension UniqueElements {
    @inlinable
    public func _copyToContiguousArray() -> ContiguousArray<Element> {
        elements._copyToContiguousArray()
    }

    @inlinable
    public func _customContainsEquatableElement(_ element: Element) -> Bool? {
        contains(element)
    }

    @inlinable
    public func _customIndexOfEquatableElement(_ element: Element) -> Int?? {
        .some(firstIndex(of: element))
    }

    @inlinable
    public func _customLastIndexOfEquatableElement(_ element: Element) -> Int?? {
        .some(firstIndex(of: element))
    }
}

extension UniqueElements: ExpressibleByArrayLiteral {
    @inlinable
    public init(arrayLiteral elements: Element...) {
        self.init(OrderedSet(elements))
    }
}

/// Collections are equal when they hold the same elements in the same order.
extension UniqueElements: Hashable {
    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.elements == rhs.elements }

    @inlinable
    public func hash(into hasher: inout Hasher) { hasher.combine(elements) }
}

extension UniqueElements: CustomStringConvertible {
    public var description: String { elements.description }
}

extension UniqueElements: Sendable where Element: Sendable {}
extension UniqueElements.Storage: Sendable where Element: Sendable {}
