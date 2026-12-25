/// Views carry the opt-in through composition, including graphs without a vertex list.
/// Checking graph elements for exhaustion would invoke client code or read a lazy graph twice.
@usableFromInline
protocol TaskCancellableGraph {
    static var checksTaskCancellation: Bool { get }
}

extension CancellableGraphView: TaskCancellableGraph {
    @inlinable static var checksTaskCancellation: Bool { true }
}

/// A product may have two ordinary factors. Propagate its decision through each view.
@usableFromInline
protocol TaskCancellationView: TaskCancellableGraph {
    // Swift 5 can reuse a less visible Base witness from another view protocol.
    associatedtype CancellationBase: TaskCancellableGraph
    var base: CancellationBase { get }
}

extension TaskCancellationView {
    @inlinable static var checksTaskCancellation: Bool { CancellationBase.checksTaskCancellation }
}

@usableFromInline
protocol TaskCancellationProduct: TaskCancellableGraph {
    associatedtype Left: Graph
    associatedtype Right: Graph
    var left: Left { get }
    var right: Right { get }
}

extension TaskCancellationProduct {
    @inlinable static var checksTaskCancellation: Bool {
        GraphCancellation(Left.self).enabled || GraphCancellation(Right.self).enabled
    }

    /// The other factor may be the one that opted into cancellation.
    @inlinable static func factorVertices<G: VertexListGraph>(_ graph: G) -> [G.VertexDescriptor] {
        guard checksTaskCancellation else { return Array(graph.vertices()) }
        guard !Task.isCancelled else { return [] }
        return Array(CancellableGraphView(base: graph).vertices())
    }
}

extension CartesianProductGraph: TaskCancellationProduct {}
extension TensorProductGraph: TaskCancellationProduct {}
extension StrongProductGraph: TaskCancellationProduct {}
extension LexicographicProductGraph: TaskCancellationProduct {}

extension BipartiteGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension ComplementGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension ComputedEdgePropertyGraph: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension ComputedVertexPropertyGraph: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension FilteredGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension MemoizedGraph: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension ReversedGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension UndirectedGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension Graph {
    /// Algorithms working on copied data may stop only when the caller opted into cancellation.
    @inlinable
    var hasRunOut: Bool {
        Task.isCancelled && GraphCancellation(Self.self).enabled
    }

    // A buffered lookup can cancel inside a descriptor's hash or equality check.
    @inlinable
    func indexedValue<Value>(_ read: @autoclosure () -> Value, or empty: Value) -> Value {
        guard !hasRunOut else { return empty }
        let value = read()
        return hasRunOut ? empty : value
    }
}

/// Resolve the graph's opt-in once for an iterator that polls in its inner loop.
/// The current task can change between calls to next(), so only cache the opt-in.
@usableFromInline
struct GraphCancellation: Sendable {
    @usableFromInline let enabled: Bool

    @inlinable init(enabled: Bool) { self.enabled = enabled }

    @inlinable init<G: Graph>(_ type: G.Type) {
        enabled = (type as? any TaskCancellableGraph.Type)?.checksTaskCancellation ?? false
    }

    @inlinable var hasRunOut: Bool { enabled && Task.isCancelled }

    /// A count can open a single-pass row or run a user-supplied getter.
    /// Keep a legitimate zero distinct from a read interrupted by cancellation.
    @inlinable func readCount(_ read: @autoclosure () -> Int) -> Int? {
        checkedRead(read())
    }

    /// Reading a result can invoke client code, including a vertex's hash function.
    @inlinable func checkedRead<Value>(_ read: @autoclosure () -> Value) -> Value? {
        guard !hasRunOut else { return nil }
        let value = read()
        return hasRunOut ? nil : value
    }

    /// A cancelled second read also discards the first contribution.
    @inlinable func combinedCount(
        _ left: @autoclosure () -> Int,
        _ right: @autoclosure () -> Int,
        _ combine: (Int, Int) -> Int
    ) -> Int {
        guard let a = readCount(left()), let b = readCount(right()) else { return 0 }
        return combine(a, b)
    }

    @inlinable func check() throws {
        if enabled { try Task.checkCancellation() }
    }

    /// Avoid opening a vertex list or row after cancellation. Ordinary
    /// graphs can iterate the original sequence without polling each element.
    @inlinable func forEach<S: Sequence>(_ input: @autoclosure () -> S, _ visit: (S.Element) -> Void) {
        guard !hasRunOut else { return }
        if enabled {
            for element in elements(input()) { visit(element) }
        } else {
            for element in input() { visit(element) }
        }
    }

    /// A buffered sort can keep comparing after the original iterator ends.
    /// Throw out of the comparator so cancellation never changes its ordering.
    @inlinable func sorted<S: Sequence>(
        _ input: @autoclosure () -> S,
        by precedes: (S.Element, S.Element) -> Bool
    ) -> [S.Element] {
        guard enabled else { return input().sorted(by: precedes) }
        var result = collected(input())
        sort(&result, by: precedes)
        return result
    }

    /// Sort an already collected row without enumerating it a second time.
    @inlinable func sort<Element>(_ result: inout [Element], by precedes: (Element, Element) -> Bool) {
        guard enabled else {
            result.sort(by: precedes)
            return
        }
        do {
            try result.sort { first, second in
                try Task.checkCancellation()
                let ordered = precedes(first, second)
                try Task.checkCancellation()
                return ordered
            }
            if hasRunOut { result = [] }
        } catch {
            result = []
        }
    }

    @inlinable func collected<S: Sequence>(_ input: @autoclosure () -> S) -> [S.Element] {
        guard enabled else { return Array(input()) }
        guard !hasRunOut else { return [] }
        let result = Array(elements(input()))
        return hasRunOut ? [] : result
    }

    /// Caller-supplied sequences and buffered rows bypass the graph's checks.
    /// Check before requesting each element and again before using it, since next() can cancel.
    @inlinable func elements<S: Sequence>(_ input: S) -> some Sequence<S.Element> {
        sequence(state: hasRunOut ? nil : input.makeIterator()) { iterator in
            guard !hasRunOut, let element = iterator?.next(), !hasRunOut else { return nil }
            return element
        }
    }
}

// Make the default opt-out visible when the compiler specializes a product
// over concrete storage. Other graphs still default to false in GraphCancellation.
@usableFromInline
protocol UncancellableStorage: TaskCancellableGraph {}

extension UncancellableStorage {
    @inlinable static var checksTaskCancellation: Bool { false }
}

extension InlineGraph: UncancellableStorage {}
extension StorageBackedAdjacencyList: UncancellableStorage {}
extension AdjacencyMatrix: UncancellableStorage {}
extension LazyIncidenceGraph: UncancellableStorage {}
