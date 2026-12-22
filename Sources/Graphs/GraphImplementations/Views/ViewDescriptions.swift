// Printing a view shows the rows it presents. The synthesized text would list the base graph and the closures instead.
// Like a traversal, this reads every vertex and its outgoing edges.

extension IncidenceGraph where Self: VertexListGraph {
    /// One line per vertex, with edge values in parentheses if the view can read them from its base.
    func viewText() -> String {
        guard let valued = self as? any EdgeValuedGraph & IncidenceGraph & VertexListGraph else { return adjacencyText() }
        return valued.valuedText()
    }
}

extension IncidenceGraph where Self: VertexListGraph & EdgeValuedGraph {
    fileprivate func valuedText() -> String {
        Payload.self == Void.self ? adjacencyText() : adjacencyText { "\(self[$0])" }
    }
}

extension UndirectedGraphView: CustomStringConvertible where Base: VertexListGraph {
    /// One line per vertex with the edges in both directions, such as `B → C (2), A (4)`.
    public var description: String { viewText() }
}

extension ReversedGraphView: CustomStringConvertible where Base: BidirectionalGraph & VertexListGraph {
    /// One line per vertex with its reversed edges, such as `B → A (4)`.
    public var description: String { viewText() }
}

extension FilteredGraphView: CustomStringConvertible where Base: VertexListGraph {
    /// One line per vertex with its remaining edges, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension InducedSubgraph: CustomStringConvertible {
    /// One line per vertex with its remaining edges, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension SelectedEdges: CustomStringConvertible where Base: VertexListGraph {
    /// One line per vertex with its remaining edges, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension ComplementGraphView: CustomStringConvertible {
    /// One line per vertex with the vertices it is not connected to, such as `A → D`.
    public var description: String { viewText() }
}

extension OrderedIncidences: CustomStringConvertible where Base: VertexListGraph {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension DAGView: CustomStringConvertible {
    /// One line per vertex in topological order, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension BipartiteGraphView: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension IncomingEdgeIndex: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension MemoizedGraph: CustomStringConvertible where Base: VertexListGraph {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension CancellableGraphView: CustomStringConvertible where Base: IncidenceGraph & VertexListGraph {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension ComputedVertexPropertyGraph: CustomStringConvertible where Base: IncidenceGraph & VertexListGraph {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension ComputedEdgePropertyGraph: CustomStringConvertible where Base: IncidenceGraph & VertexListGraph {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension MirroredBinaryForest: CustomStringConvertible where Base: VertexListGraph {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension IndexedRootedTree: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension IndexedTree: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension ForestIndex: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension IncidenceSnapshot: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`.
    public var description: String { viewText() }
}

extension CartesianProductGraph: CustomStringConvertible where G: VertexListGraph, H: VertexListGraph {
    /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
    public var description: String { viewText() }
}

extension TensorProductGraph: CustomStringConvertible where G: VertexListGraph, H: VertexListGraph {
    /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
    public var description: String { viewText() }
}

extension StrongProductGraph: CustomStringConvertible where G: VertexListGraph, H: VertexListGraph {
    /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
    public var description: String { viewText() }
}

extension LexicographicProductGraph: CustomStringConvertible where G: VertexListGraph {
    /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
    public var description: String { viewText() }
}
