// Vertex positions in preorder are stable across subtree views. The edge at
// position i - 1 is the incoming edge of the vertex at i for every i > 0.
struct TreeStorage<Vertex: Hashable, Edge> {
    struct Node {
        let parent: Int
        let depth: Int
        var end: Int
        var children: [Edge] = []
    }

    var positions: [Vertex: Int]
    var order: [Vertex]
    var nodes: [Node]
    var edges: [Edge] = []

    // A selected tree can omit a parallel edge with the same endpoints.
    // Whole-tree indexing needs no additional constraint on Edge.
    var matches: (@Sendable (Edge, Edge) -> Bool)?

    mutating func append(_ vertex: Vertex, via edge: Edge, to parent: Int) {
        let position = order.count
        let depth = nodes[parent].depth + 1
        nodes[parent].children.append(edge)
        edges.append(edge)
        positions[vertex] = position
        order.append(vertex)
        nodes.append(.init(parent: parent, depth: depth, end: position + 1))
    }

    init(root: Vertex) {
        positions = [root: 0]
        order = [root]
        nodes = [Node(parent: 0, depth: 0, end: 1)]
    }
}

extension TreeStorage.Node: Sendable where Edge: Sendable {}
extension TreeStorage: Sendable where Vertex: Sendable, Edge: Sendable {}

extension IndexedRootedTree {
    init(indexing graph: Base, from root: VertexDescriptor, throughDepth limit: UInt?) {
        var forest = DepthFirstSearch<Base>.Forest(graph: graph, observation: nil)
        _ = forest.startTree(at: root)
        self.init(base: graph, root: root) {
            let step = forest.advance(allowing: { _, _, _ in true })
            if case .discovered(_, _, let depth) = step, depth == limit { forest.pruneCurrentVertex() }
            return step
        }
    }

    // Consume a single DFS tree. A forest can share its visit table across roots.
    init(
        base: Base,
        root: VertexDescriptor,
        matches: (@Sendable (EdgeDescriptor, EdgeDescriptor) -> Bool)? = nil,
        next: () -> DepthFirstSearch<Base>.Forest.Step?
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
