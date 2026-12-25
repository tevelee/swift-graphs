// Vertex positions in preorder are stable across subtree views. The edge at
// position i - 1 is the incoming edge of the vertex at i for every i > 0.
@usableFromInline
struct TreeStorage<Vertex: Hashable, Edge> {
    @usableFromInline
    struct Node {
        @usableFromInline let parent: Int
        @usableFromInline let depth: Int
        @usableFromInline var end: Int
        @usableFromInline var children: [Edge] = []

        @inlinable
        init(parent: Int, depth: Int, end: Int) {
            self.parent = parent
            self.depth = depth
            self.end = end
        }
    }

    @usableFromInline var positions: [Vertex: Int]
    @usableFromInline var order: [Vertex]
    @usableFromInline var nodes: [Node]
    @usableFromInline var edges: [Edge] = []

    // A selected tree can omit a parallel edge with the same endpoints.
    // Whole-tree indexing needs no additional constraint on Edge.
    @usableFromInline var matches: (@Sendable (Edge, Edge) -> Bool)?

    @inlinable
    mutating func append(_ vertex: Vertex, via edge: Edge, to parent: Int) {
        let position = order.count
        let depth = nodes[parent].depth + 1
        nodes[parent].children.append(edge)
        edges.append(edge)
        positions[vertex] = position
        order.append(vertex)
        nodes.append(.init(parent: parent, depth: depth, end: position + 1))
    }

    @inlinable
    init(root: Vertex) {
        positions = [root: 0]
        order = [root]
        nodes = [Node(parent: 0, depth: 0, end: 1)]
    }
}

extension TreeStorage.Node: Sendable where Edge: Sendable {}
extension TreeStorage: Sendable where Vertex: Sendable, Edge: Sendable {}

extension IndexedRootedTree {
    @inlinable
    init(indexing graph: Base, from root: VertexDescriptor, throughDepth limit: UInt?) {
        var forest = DepthFirstSearchVisits<Base>.Forest(graph: graph, observation: nil)
        _ = forest.startTree(at: root)
        self.init(base: graph, root: root) {
            let step = forest.advance(allowing: { _, _, _ in true })
            if case .discovered(_, _, let depth) = step, depth == limit { forest.pruneCurrentVertex() }
            return step
        }
    }

    // Consume a single DFS tree. A forest can share its visit table across roots.
    @inlinable
    init(
        base: Base,
        root: VertexDescriptor,
        matches: (@Sendable (EdgeDescriptor, EdgeDescriptor) -> Bool)? = nil,
        next: () -> DepthFirstSearchVisits<Base>.Forest.Step?
    ) {
        var storage = TreeStorage<VertexDescriptor, EdgeDescriptor>(root: root)
        storage.matches = matches
        var current = 0
        let cancellation = GraphCancellation(Base.self)
        while !cancellation.hasRunOut, let step = next() {
            switch step {
                case .discovered(let vertex, let edge, _):
                    if let edge {
                        storage.append(vertex, via: edge, to: current)
                        current = storage.order.count - 1
                    }
                case .finished:
                    storage.nodes[current].end = storage.order.count
                    current = storage.nodes[current].parent
            }
        }
        // Keep cancelled indexing structurally sound until withTaskCancellation returns.
        if cancellation.hasRunOut { storage = TreeStorage(root: root) }
        self.init(base: base, storage: storage, bounds: storage.order.indices)
    }
}
