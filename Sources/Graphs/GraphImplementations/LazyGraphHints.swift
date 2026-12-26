// A lazy graph can have infinitely many vertices. These whole-graph checks need a finite list.
extension LazyIncidenceGraph where Vertex: Hashable {
    @available(*, unavailable, message: "Supply all vertices with 'withVertices(_:)' before checking the whole graph.")
    public func isConnected() -> Bool { fatalError("unavailable") }

    @available(*, unavailable, message: "Supply all vertices with 'withVertices(_:)' before checking the whole graph.")
    public func isCyclic() -> Bool { fatalError("unavailable") }

    @available(*, unavailable, message: "Supply all vertices with 'withVertices(_:)' before checking the whole graph.")
    public func isBipartite() -> Bool { fatalError("unavailable") }
}
