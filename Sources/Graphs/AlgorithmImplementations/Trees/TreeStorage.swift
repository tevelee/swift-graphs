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

    init(root: Vertex) {
        positions = [root: 0]
        order = [root]
        nodes = [Node(parent: 0, depth: 0, end: 1)]
    }
}

extension TreeStorage.Node: Sendable where Edge: Sendable {}
extension TreeStorage: Sendable where Vertex: Sendable, Edge: Sendable {}

extension RootedTree {
    init(indexing graph: Base, from root: VertexDescriptor, throughDepth limit: UInt?) {
        var storage = TreeStorage<VertexDescriptor, EdgeDescriptor>(root: root)
        var forest = DepthFirstSearch<Base>.Forest(graph: graph, observation: nil)
        _ = forest.startTree(at: root)
        var active: [Int] = []
        let cancellation = GraphCancellation(Base.self)
        while !cancellation.hasRunOut, let step = forest.advance(allowing: { _, _, _ in true }) {
            switch step {
                case .discovered(let vertex, let edge, let depth):
                    if let edge {
                        let parent = active[active.count - 1]
                        let position = storage.order.count
                        storage.nodes[parent].children.append(edge)
                        storage.edges.append(edge)
                        storage.positions[vertex] = position
                        storage.order.append(vertex)
                        storage.nodes.append(.init(parent: parent, depth: Int(depth), end: position + 1))
                    }
                    active.append(storage.order.count - 1)
                    if depth == limit { forest.pruneCurrentVertex() }
                case .finished:
                    storage.nodes[active.removeLast()].end = storage.order.count
            }
        }
        // Keep the result structurally sound even inside a cancelled closure.
        // withTaskCancellation discards this result when the closure returns.
        if cancellation.hasRunOut { storage = TreeStorage(root: root) }
        self.init(base: graph, storage: storage, bounds: storage.order.indices)
    }
}
