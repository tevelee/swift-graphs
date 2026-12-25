extension AlgorithmObserving {
    /// Attaches a reusable synchronous observation in the same order as closure-based handlers.
    @inlinable
    public func observing(_ observation: AlgorithmObservation<Event>) -> ObservedAlgorithm<Self> {
        .init(base: self, observation: observation)
    }
}
