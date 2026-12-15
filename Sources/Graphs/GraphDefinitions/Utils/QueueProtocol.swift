import DequeModule
import HeapModule

extension Deque {
    @inlinable
    mutating func enqueue(_ element: Element) {
        append(element)
    }

    @inlinable
    mutating func dequeue() -> Element? {
        popFirst()
    }
}

/// A priority queue implementation using a heap.
@usableFromInline
struct PriorityQueue<Element: Comparable> {
    @usableFromInline
    var heap = Heap<Element>()

    @inlinable
    init() {}

    @inlinable
    var isEmpty: Bool {
        heap.isEmpty
    }

    @inlinable
    mutating func enqueue(_ element: Element) {
        heap.insert(element)
    }

    @inlinable
    mutating func dequeue() -> Element? {
        heap.popMin()
    }
}
