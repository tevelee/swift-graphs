/// A search that can suspend between individual events, even within an outgoing row.
///
/// Each iterator has its own search state. A conformer must advance only to
/// the next event and deliver that event to the observation before yielding it.
public protocol EventIterableSearch: AlgorithmObservationSequence {
    /// Starts an independent event iterator with an optional observer.
    func makeEventIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<Event>
}

extension EventIterableSearch {
    /// Advances one event per request. Keep the iterator to resume the search.
    ///
    /// For Dijkstra and uniform-cost search, the vertex event precedes opening
    /// its row and the edge event precedes reading its weight. An input may
    /// itself prepare a whole row at once. Keep the graph stable while iterating.
    /// Iterating visits separately starts another search.
    @inlinable public func events() -> some LazySequenceProtocol & Sequence<Event> {
        AnySequence { self.makeEventIterator(observation: nil) }.lazy
    }
}

extension ObservedAlgorithm: EventIterableSearch where Base: EventIterableSearch {
    /// Runs strategy observers before observers attached to the search.
    @inlinable public func makeEventIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<Event> {
        base.makeEventIterator(observation: combinedObservation(observation))
    }
}
