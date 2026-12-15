import Graphs

struct RootedTree<Base: IncidenceGraph>: Tree, BidirectionalGraph, TopologicallyOrderedGraph where Base.VertexDescriptor: Hashable {
    typealias VertexDescriptor = Base.VertexDescriptor
    typealias EdgeDescriptor = Base.EdgeDescriptor
    typealias V = VertexDescriptor
    typealias E = EdgeDescriptor
    let base: Base
    let root: V
    private let preorder: [V]
    private let entry: [V: Int]
    private let exit: [V: Int]
    private let depths: [V: Int]
    private let parents: [V: E]
    private let rows: [V: [E]]

    fileprivate init?(_ g: Base, at r: V) where Base: VertexListGraph & EdgeListGraph {
        let n = g.vertexCount
        guard n > 0, g.edgeCount == n - 1, g.vertices().contains(r) else { return nil }
        self.init(indexing: g, from: r, throughDepth: nil)
        guard exit.count == n else { return nil }
    }

    fileprivate init(indexing g: Base, from r: V, throughDepth limit: UInt?) {
        var entries = [V: Int]()
        var ends = [V: Int]()
        var order = [V]()
        var depth = [r: 0]
        var incoming = [V: E]()
        var outgoing = [V: [E]]()
        var traversal = DFSSearch<Base>()
        if let limit { traversal = traversal.withinDepth(limit) }
        let visits = g.search(
            from: r,
            using: traversal.observing { event in
                switch event {
                    case .vertexDiscovered(let v):
                        entries[v] = order.count
                        order.append(v)
                    case .vertexFinished(let v):
                        ends[v] = order.count
                    case .treeEdgeTraversed(let edge):
                        let u = g.source(of: edge)!
                        let v = g.destination(of: edge)!
                        outgoing[u, default: []].append(edge)
                        incoming[v] = edge
                        depth[v] = depth[u]! + 1
                    default: break
                }
            }
        )
        for _ in visits {}
        base = g
        root = r
        preorder = order
        entry = entries
        exit = ends
        depths = depth
        parents = incoming
        rows = outgoing
    }
    private init(_ tree: Self, root r: V) {
        base = tree.base
        root = r
        preorder = tree.preorder
        entry = tree.entry
        exit = tree.exit
        depths = tree.depths
        parents = tree.parents
        rows = tree.rows
    }
    private func interval(_ v: V) -> Range<Int> { entry[v]! ..< exit[v]! }
    func vertices() -> ArraySlice<V> { preorder[interval(root)] }
    var vertexCount: Int { interval(root).count }
    func contains(_ v: V) -> Bool { entry[v].map(interval(root).contains) ?? false }
    func isAncestor(_ a: V, of v: V) -> Bool { a != v && contains(a) && contains(v) && interval(a).contains(entry[v]!) }
    var topologicalOrder: ArraySlice<V> { vertices() }
    func depth(of v: V) -> Int? { contains(v) ? depths[v]! - depths[root]! : nil }
    func subtree(rootedAt v: V) -> Self? { contains(v) ? Self(self, root: v) : nil }
    func outgoingEdges(of v: V) -> [E] { contains(v) ? rows[v, default: []] : [] }
    func incomingEdges(of v: V) -> [E] {
        guard v != root, contains(v), let edge = parents[v] else { return [] }
        return [edge]
    }
    func inDegree(of v: V) -> Int { incomingEdges(of: v).count }
    func outDegree(of v: V) -> Int { outgoingEdges(of: v).count }
    func destination(of edge: E) -> V? {
        guard let u = base.source(of: edge), let v = base.destination(of: edge), contains(u), incomingEdges(of: v).first.flatMap(base.source) == u else {
            return nil
        }
        return v
    }
    func source(of edge: E) -> V? { destination(of: edge) == nil ? nil : base.source(of: edge) }
    func lowestCommonAncestor(of u: V, and v: V) -> V? {
        guard contains(u), contains(v) else { return nil }
        var a = u
        while a != v && !isAncestor(a, of: v) { a = parent(of: a)! }
        return a
    }

    // Reroot the sum of unweighted distances in one pass after indexing.
    func distanceSums() -> [V: Int] {
        var sums = [root: vertices().reduce(0) { $0 + depth(of: $1)! }]
        for v in vertices().dropFirst() {
            sums[v] = sums[parent(of: v)!]! + vertexCount - 2 * interval(v).count
        }
        return sums
    }
}
extension RootedTree: EdgeValuedGraph where Base: EdgeValuedGraph {
    subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    func rooted(at root: VertexDescriptor) -> RootedTree<Self>? { RootedTree(self, at: root) }
}

extension Tree where VertexDescriptor: Hashable {
    // Omit the limit only for a finite tree. Depth zero keeps only the root.
    func indexed(throughDepth limit: UInt? = nil) -> RootedTree<Self> {
        RootedTree(indexing: self, from: root, throughDepth: limit)
    }
}

extension Tree where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    // All children precede their parent in any reversed topological order.
    func heights() -> [VertexDescriptor: Int] {
        var result = [VertexDescriptor: Int]()
        for v in topologicalOrder.reversed() {
            result[v] = children(of: v).reduce(0) { max($0, result[$1]! + 1) }
        }
        return result
    }
}
