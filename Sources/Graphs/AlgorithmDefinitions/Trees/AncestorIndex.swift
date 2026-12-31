/// Binary lifting tables for repeated ancestor and distance queries.
///
/// Prepare one with `tree.ancestorIndex()`. The index stores descriptors and
/// integer offsets, so answering queries does not retain or traverse the tree.
/// Rebuild it after changing the topology. All queries return nil for vertices
/// outside the indexed forest. Queries between different trees return nil.
public struct AncestorIndex<Vertex: Hashable> {
    @usableFromInline let vertices: [Vertex]
    @usableFromInline let ranks: [Vertex: Int]
    @usableFromInline let depths: [Int]
    @usableFromInline let jumps: [[Int]]

    @inlinable
    init(vertices: [Vertex], ranks: [Vertex: Int], depths: [Int], jumps: [[Int]]) {
        self.vertices = vertices
        self.ranks = ranks
        self.depths = depths
        self.jumps = jumps
    }

    // Accumulate path values while resolving each parent link. Ancestor-only
    // queries use Void so the additional values have no payload.
    @inlinable
    static func build<T: RootedForest & TopologicallyOrderedGraph, Value>(
        _ tree: T,
        initial: Value,
        extending extend: (Value, T.EdgeDescriptor, (parent: Int, child: Int, count: Int)) -> Value
    ) -> (Self, [Value]) where T.VertexDescriptor == Vertex {
        let cancellation = GraphCancellation(T.self)
        let empty: (Self, [Value]) = (Self(vertices: [], ranks: [:], depths: [], jumps: []), [])
        var order: [Vertex] = []
        var index: [Vertex: Int] = [:]
        guard !cancellation.hasRunOut else { return empty }
        let traversal = tree.topologicalOrder
        // Reserve before hashing so growth cannot rehash earlier vertices after cancellation.
        // Counting a filtered order could consume a full pass.
        if let indexed = traversal as? any RandomAccessCollection {
            guard let count = cancellation.readCount(indexed.count) else { return empty }
            order.reserveCapacity(count)
            index.reserveCapacity(count)
        }
        for vertex in traversal {
            guard !cancellation.hasRunOut else { return empty }
            index[vertex] = order.count
            guard !cancellation.hasRunOut else { return empty }
            order.append(vertex)
        }

        // Every parent precedes its children, even in a noncontiguous order.
        var values = Array(repeating: initial, count: order.count)
        var depth = Array(repeating: 0, count: order.count)
        var parents = Array(order.indices)
        var height = 0
        func link(_ i: Int, _ j: Int, _ edge: T.EdgeDescriptor) {
            values[j] = extend(values[i], edge, (i, j, order.count))
            parents[j] = i
            depth[j] = depth[i] + 1
            height = max(height, depth[j])
        }
        if let scan = tree.preorderLinks {
            scan(0, link)
        } else {
            for (i, vertex) in order.enumerated() {
                guard !cancellation.hasRunOut else { return empty }
                for edge in tree.outgoingEdges(of: vertex) {
                    guard !cancellation.hasRunOut, let child = tree.destination(of: edge),
                        !cancellation.hasRunOut, let j = index[child], !cancellation.hasRunOut
                    else { return empty }
                    link(i, j, edge)
                }
            }
        }
        guard !cancellation.hasRunOut else { return empty }

        // Row k jumps 2^k edges. The root points to itself internally.
        var rows = [parents]
        var span = 1
        while span <= height / 2 {
            let previous = rows[rows.count - 1]
            var next: [Int] = []
            next.reserveCapacity(order.count)
            for i in previous {
                guard !cancellation.hasRunOut else { return empty }
                next.append(previous[i])
            }
            rows.append(next)
            span *= 2
        }
        guard !cancellation.hasRunOut else { return empty }
        return (Self(vertices: order, ranks: index, depths: depth, jumps: rows), values)
    }

    @inlinable
    func lift(_ rank: Int, by steps: Int) -> Int {
        var i = rank
        var k = steps
        var bit = 0
        while k != 0 {
            if k & 1 == 1 { i = jumps[bit][i] }
            k >>= 1
            bit += 1
        }
        return i
    }

    /// Returns the immediate parent, or nil at the root. Expected O(1).
    @inlinable
    public func parent(of vertex: Vertex) -> Vertex? { ancestor(of: vertex, steps: 1) }

    /// Returns the vertex reached by moving the specified number of edges toward the root.
    /// Zero returns the vertex itself. Negative steps and jumps beyond the root return nil.
    /// - Complexity: O(log(steps + 2)) time.
    @inlinable
    public func ancestor(of vertex: Vertex, steps: Int) -> Vertex? {
        guard let i = ranks[vertex], steps >= 0, steps <= depths[i] else { return nil }
        return vertices[lift(i, by: steps)]
    }

    @inlinable
    func commonRank(_ u: Int, _ v: Int) -> Int? {
        let level = min(depths[u], depths[v])
        var a = lift(u, by: depths[u] - level)
        var b = lift(v, by: depths[v] - level)
        if a == b { return a }
        for row in jumps.reversed() where row[a] != row[b] {
            a = row[a]
            b = row[b]
        }
        // Each root points to itself. Chains in different components
        // still have distinct parents after every possible jump.
        return jumps[0][a] == jumps[0][b] ? jumps[0][a] : nil
    }

    @inlinable
    func pathRanks(from first: Vertex, to second: Vertex) -> (Int, Int, Int)? {
        guard let a = ranks[first], let b = ranks[second], let common = commonRank(a, b) else { return nil }
        return (a, common, b)
    }

    /// Returns the deepest vertex on both root paths. A vertex counts as its own ancestor here.
    /// - Complexity: O(log(h + 2)) time for tree height h.
    @inlinable
    public func lowestCommonAncestor(of first: Vertex, and second: Vertex) -> Vertex? {
        guard let (_, common, _) = pathRanks(from: first, to: second) else { return nil }
        return vertices[common]
    }

    /// Returns the number of edges on the unique path between the vertices, ignoring direction and weights.
    /// - Complexity: O(log(h + 2)) time for tree height h.
    @inlinable
    public func distance(from first: Vertex, to second: Vertex) -> Int? {
        guard let (a, common, b) = pathRanks(from: first, to: second) else { return nil }
        let depth = depths[common]
        return (depths[a] - depth) + (depths[b] - depth)
    }

    /// Returns the vertex after `offset` hops along the unique path, ignoring direction.
    /// Zero selects the source. Returns nil outside the path or across components.
    /// - Complexity: O(log(h + 2)) time for height h, without constructing the path.
    @inlinable
    public func vertex(at offset: Int, from source: Vertex, to destination: Vertex) -> Vertex? {
        guard offset >= 0, let (a, common, b) = pathRanks(from: source, to: destination) else { return nil }
        let ascent = depths[a] - depths[common]
        if offset <= ascent { return vertices[lift(a, by: offset)] }

        // On the descending leg, count the remaining steps back from the destination.
        let descent = depths[b] - depths[common]
        let traveled = offset - ascent
        guard traveled <= descent else { return nil }
        return vertices[lift(b, by: descent - traveled)]
    }
}

extension AncestorIndex: Sendable where Vertex: Sendable {}

extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Prepares an index for repeated ancestor, lowest common ancestor and distance queries.
    ///
    /// The order and outgoing edges supply all parent links. A forward-only tree can
    /// therefore use the same index as a bidirectional tree. Indexed rooted trees
    /// and forests reuse saved positions without querying the base graph.
    /// - Complexity: O(V log(h + 2)) expected time and space for height h.
    @inlinable
    public func ancestorIndex() -> AncestorIndex<VertexDescriptor> {
        AncestorIndex.build(self, initial: ()) { _, _, _ in }.0
    }
}
