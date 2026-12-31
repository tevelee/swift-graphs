/// A claim that failed an independent check against the supplied graph.
///
/// New checks can report additional failures. Handle the cases you can recover
/// from and propagate the rest with a `default` branch.
#if hasAttribute(nonexhaustive)
    @nonexhaustive
#endif
public enum VerificationError: Error, Equatable {
    /// The sides or color classes fail to partition the vertices, or an edge stays within one group.
    case invalidPartition
    /// The order omits or repeats vertices, or an edge does not point forward.
    case invalidOrder
    /// The proposed cycle is missing, malformed or unsupported by the graph.
    case invalidCycle
    /// A saved path has a missing vertex or a step that no longer follows a live edge.
    case invalidPath
    /// A selected edge or a saved partner disagrees with the bipartite graph.
    case invalidMatching
    /// An alternating path can increase the matching size.
    case augmentingPath
    /// Source and sink must be distinct vertices of the supplied graph.
    case invalidTerminals
    /// An edge capacity, flow bound or residual capacity is inconsistent.
    case invalidCapacity
    /// The flow entries, vertex balances or reported value are inconsistent.
    case invalidFlow
    /// The reported sides, crossing edges or cut capacity fail to certify the flow.
    case invalidCut
    /// An exact intermediate sum cannot be represented in the supplied integer type.
    case overflow
}
