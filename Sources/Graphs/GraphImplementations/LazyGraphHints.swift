// A lazy graph can have infinitely many vertices. Only the defaults need these hints.
// An explicit strategy can supply its own vertex domain.
extension LazyIncidenceGraph where Vertex: Hashable {
    @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
    public func isConnected() -> Bool { fatalError("unavailable") }

    @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
    public func isCyclic() -> Bool { fatalError("unavailable") }

    @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
    public func isBipartite() -> Bool { fatalError("unavailable") }

    @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
    public func bipartition() -> (left: [Vertex], right: [Vertex])? { fatalError("unavailable") }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
        public func connectedComponents() -> ConnectedComponentsResult<Vertex> { fatalError("unavailable") }

        @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
        public func stronglyConnectedComponents() -> StronglyConnectedComponentsResult<Vertex> { fatalError("unavailable") }

        @available(*, unavailable, message: "Use 'withVertices(_:)' for the whole graph or 'induced(by:)' for a finite selection.")
        public func topologicalSort() -> TopologicalSortResult<Vertex> { fatalError("unavailable") }
    #endif
}
