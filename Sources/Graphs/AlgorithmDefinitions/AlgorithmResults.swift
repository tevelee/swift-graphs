/// A repeatable, observable sequence. Each iterator builds its own algorithm
/// state on the first request. Keep the graph and its inputs stable during iteration.
public struct AlgorithmResults<Element, Event>: AlgorithmObservationSequence {
    @usableFromInline let start: (AlgorithmObservation<Event>?) -> AnyIterator<Element>

    /// Creates a sequence with independent state for each iteration.
    @inlinable public init(_ start: @escaping (AlgorithmObservation<Event>?) -> AnyIterator<Element>) {
        self.start = start
    }

    /// Starts an independent iteration with no observer.
    @inlinable public func makeIterator() -> AnyIterator<Element> { makeIterator(observation: nil) }

    /// Forwards events as the caller requests results.
    @inlinable public func makeIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<Element> {
        var iterator: AnyIterator<Element>?
        var finished = false
        return AnyIterator {
            guard !finished else { return nil }
            if iterator == nil { iterator = start(observation) }
            guard let element = iterator?.next() else {
                finished = true
                iterator = nil
                return nil
            }
            return element
        }
    }
}
