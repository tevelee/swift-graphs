/// A strategy that can veto a candidate step before discovery or relaxation.
public protocol TraversalConfigurable {
    /// The graph whose endpoints the policy receives.
    associatedtype Graph: IncidenceGraph

    /// Adds a rule without replacing previously attached policies.
    func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self
}

extension TraversalConfigurable {
    /// Accepts a step only if this predicate and all earlier rules allow it.
    /// The arguments are the current vertex and proposed destination, in that order.
    @inlinable
    public func allowing(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal(predicate)
    }

    /// Rejects matching steps. Another route to the same destination remains eligible.
    @inlinable
    public func disallowing(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowing { from, to in !predicate(from, to) }
    }

    /// Rejects steps into excluded vertices. The caller-supplied source is always eligible.
    @inlinable
    public func excluding(_ vertices: Set<Graph.VertexDescriptor>) -> Self where Graph.VertexDescriptor: Hashable {
        disallowing { _, to in vertices.contains(to) }
    }
}

// A rule can cancel the current task even when it accepts the step. Check
// between callbacks while keeping endpoint-only policies free of visit snapshots.
extension GraphCancellation {
    @inlinable
    func appendingRule<Candidate>(
        _ rule: @escaping (Candidate) -> Bool,
        to earlier: ((Candidate) -> Bool)?
    ) -> (Candidate) -> Bool {
        { (earlier?($0) ?? true) && !hasRunOut && rule($0) }
    }

    @inlinable
    func appendingRule<Vertex>(
        _ rule: @escaping (Vertex, Vertex) -> Bool,
        to earlier: @escaping (Vertex, Vertex) -> Bool
    ) -> (Vertex, Vertex) -> Bool {
        { earlier($0, $1) && !hasRunOut && rule($0, $1) }
    }
}
