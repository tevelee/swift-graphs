extension BipartiteGraph {
    // An index can cover just one component or a slice of a tree. Walk that
    // slice once, without opening either partition of the whole graph.
    @inlinable
    func members<S: Sequence<VertexDescriptor>>(of side: BipartitePartition, among vertices: S) -> LazyFilterSequence<S> {
        let cancellation = GraphCancellation(Self.self)
        guard cancellation.enabled else { return vertices.lazy.filter { partition(of: $0) == side } }
        return vertices.lazy.filter { cancellation.checkedRead(partition(of: $0) == side) ?? false }
    }
}

extension IndexedRootedTree: BipartiteGraph where Base: BipartiteGraph {
    /// Lists the tree's left vertices in vertex order.
    @inlinable
    public func leftPartition() -> LazyFilterSequence<Vertices> { base.members(of: .left, among: vertices()) }

    /// Lists the tree's right vertices in vertex order.
    @inlinable
    public func rightPartition() -> LazyFilterSequence<Vertices> { base.members(of: .right, among: vertices()) }

    /// Returns the declared side, or nil outside this tree.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        contains(vertex: vertex) ? indexedValue(base.partition(of: vertex), or: nil) : nil
    }
}

extension IndexedTree: BipartiteGraph where Base: BipartiteGraph {
    /// Lists the component's left vertices in vertex order.
    @inlinable
    public func leftPartition() -> LazyFilterSequence<Vertices> { index.leftPartition() }

    /// Lists the component's right vertices in vertex order.
    @inlinable
    public func rightPartition() -> LazyFilterSequence<Vertices> { index.rightPartition() }

    /// Returns the declared side, or nil outside this component.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        index.partition(of: vertex)
    }
}

extension ForestIndex: BipartiteGraph where Base: BipartiteGraph {
    /// Lists the forest's left vertices in vertex order.
    @inlinable
    public func leftPartition() -> LazyFilterSequence<Vertices> { base.members(of: .left, among: vertices()) }

    /// Lists the forest's right vertices in vertex order.
    @inlinable
    public func rightPartition() -> LazyFilterSequence<Vertices> { base.members(of: .right, among: vertices()) }

    /// Returns the declared side, or nil outside this forest.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        tree(containing: vertex) != nil ? indexedValue(base.partition(of: vertex), or: nil) : nil
    }
}

extension MinimumSpanningForest: BipartiteGraph where Base: BipartiteGraph {
    /// Lists the forest's left vertices in vertex order.
    @inlinable
    public func leftPartition() -> LazyFilterSequence<Vertices> { base.members(of: .left, among: vertices()) }

    /// Lists the forest's right vertices in vertex order.
    @inlinable
    public func rightPartition() -> LazyFilterSequence<Vertices> { base.members(of: .right, among: vertices()) }

    /// Returns the declared side, or nil outside this forest.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        contains(vertex: vertex) ? indexedValue(base.partition(of: vertex), or: nil) : nil
    }
}

extension MinimumSpanningTree: BipartiteGraph where Base: BipartiteGraph {
    /// Lists the tree's left vertices in vertex order.
    @inlinable
    public func leftPartition() -> LazyFilterSequence<Vertices> { forest.leftPartition() }

    /// Lists the tree's right vertices in vertex order.
    @inlinable
    public func rightPartition() -> LazyFilterSequence<Vertices> { forest.rightPartition() }

    /// Returns the declared side, or nil outside this tree.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        forest.partition(of: vertex)
    }
}
