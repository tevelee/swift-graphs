/// A claim that failed an independent check against the supplied graph.
public enum VerificationError: Error, Equatable {
    /// The sides fail to partition the vertices or an edge stays on one side.
    case invalidPartition
    /// The order omits or repeats vertices, or an edge does not point forward.
    case invalidOrder
    /// The proposed cycle is missing, malformed or unsupported by the graph.
    case invalidCycle
}
