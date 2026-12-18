import VerificationModel

extension Input {
    /// Retain the original IDs in the first half. A reverse traversal must
    /// identify the matching incidence in the second half.
    var withFlippedIncidences: Input {
        var result = self
        result.edges += edges.map { Arc(source: $0.target, target: $0.source, weight: $0.weight, capacity: $0.capacity) }
        return result
    }
}
