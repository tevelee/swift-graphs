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
    // Swift Collections supplies the storage. Keep its types out of public signatures,
    // so a new major version of that package does not require one here.
    @usableFromInline let storage: OrderedSet<Element>

    @inlinable
    init(_ storage: OrderedSet<Element>) {
        self.storage = storage
    }

    /// The elements as an array. Reading it copies nothing.
    @inlinable public var elements: [Element] { storage.elements }

    /// Keeps the first occurrence of each element.
    /// - Complexity: O(n) expected time for n elements, or O(1) if they already are `UniqueElements`.
    @inlinable
    public init(_ elements: some Sequence<Element>) {
        self = elements as? Self ?? Self(OrderedSet(elements))
    }

    /// Whether the collection holds the element.
    /// - Complexity: O(1) expected time.
    @inlinable
    public func contains(_ element: Element) -> Bool {
        storage.contains(element)
    }

    /// The position of the element, or `nil` if it is absent.
    /// - Complexity: O(1) expected time.
    @inlinable
    public func firstIndex(of element: Element) -> Int? {
        storage.firstIndex(of: element)
    }

    /// The position of the element, or `nil` if it is absent. An element occurs at most once.
    /// - Complexity: O(1) expected time.
    @inlinable
    public func lastIndex(of element: Element) -> Int? {
        storage.firstIndex(of: element)
    }
}

extension UniqueElements: RandomAccessCollection {
    @inlinable public var startIndex: Int { 0 }
    @inlinable public var endIndex: Int { storage.count }
    @inlinable public subscript(position: Int) -> Element { storage[position] }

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
        storage._copyToContiguousArray()
    }

    @inlinable
    public func _customContainsEquatableElement(_ element: Element) -> Bool? {
        storage.contains(element)
    }

    @inlinable
    public func _customIndexOfEquatableElement(_ element: Element) -> Int?? {
        .some(storage.firstIndex(of: element))
    }

    @inlinable
    public func _customLastIndexOfEquatableElement(_ element: Element) -> Int?? {
        .some(storage.firstIndex(of: element))
    }
}

extension UniqueElements: ExpressibleByArrayLiteral {
    @inlinable
    public init(arrayLiteral elements: Element...) {
        self.init(OrderedSet(elements))
    }
}

/// Collections are equal when they hold the same elements in the same order.
extension UniqueElements: Hashable {}

extension UniqueElements: CustomStringConvertible {
    public var description: String { elements.description }
}

extension UniqueElements: Sendable where Element: Sendable {}
