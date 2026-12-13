/// A reusable rule for directed steps. Rules run in declaration order until one vetoes a step.
public struct TraversalPolicy<Vertex> {
    @usableFromInline let allows: (Vertex, Vertex) -> Bool

    /// Creates a rule that receives the current vertex and the proposed destination.
    public init(_ allows: @escaping (Vertex, Vertex) -> Bool) {
        self.allows = allows
    }

    /// Requires both this rule and the additional predicate to accept a step.
    public func allowing(_ predicate: @escaping (Vertex, Vertex) -> Bool) -> Self {
        Self { allows($0, $1) && predicate($0, $1) }
    }

    /// Rejects steps into the given vertices. The initial source is still eligible.
    public static func excluding(_ vertices: Set<Vertex>) -> Self where Vertex: Hashable {
        Self { _, to in !vertices.contains(to) }
    }
}

/// A strategy that can veto a candidate step before discovery or relaxation.
public protocol TraversalConfigurable {
    /// The graph whose endpoints the policy receives.
    associatedtype Graph: IncidenceGraph

    /// Adds a rule without replacing previously attached policies.
    func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self
}

extension TraversalConfigurable {
    /// Applies a reusable endpoint rule to this strategy.
    public func applying(_ policy: TraversalPolicy<Graph.VertexDescriptor>) -> Self {
        allowingTraversal(policy.allows)
    }

    /// Rejects steps into excluded vertices. The caller-supplied source is always eligible.
    public func excluding(_ vertices: Set<Graph.VertexDescriptor>) -> Self where Graph.VertexDescriptor: Hashable {
        applying(.excluding(vertices))
    }
}
