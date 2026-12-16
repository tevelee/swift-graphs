/// A claim that failed an independent check against the supplied graph.
public enum VerificationError: Error, Equatable {
    /// The sides fail to partition the vertices or an edge stays on one side.
    case invalidPartition
    /// The order omits or repeats vertices, or an edge does not point forward.
    case invalidOrder
    /// The proposed cycle is missing, malformed or unsupported by the graph.
    case invalidCycle
    /// A selected edge or a saved partner disagrees with the bipartite graph.
    case invalidMatching
    /// An alternating path can increase the matching size.
    case augmentingPath
}
