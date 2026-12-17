/// Binary lifting tables for repeated ancestor and distance queries.
///
/// Prepare one with `tree.ancestorIndex()`. The index stores descriptors and
/// integer offsets, so answering queries does not retain or traverse the tree.
/// Rebuild it after changing the topology. All queries return nil for vertices
/// outside the indexed forest. Queries between different trees return nil.
public struct AncestorIndex<Vertex: Hashable> {
    private let vertices: [Vertex]
    private let ranks: [Vertex: Int]
    private let depths: [Int]
    private let jumps: [[Int]]

    fileprivate static func build<T: RootedForest & TopologicallyOrderedGraph>(_ tree: T) -> Self where T.VertexDescriptor == Vertex {
        let cancellation = GraphCancellation(T.self)
        let empty = Self(vertices: [], ranks: [:], depths: [], jumps: [])
        var order: [Vertex] = []
        var index: [Vertex: Int] = [:]
        for vertex in tree.topologicalOrder {
            guard !cancellation.hasRunOut else { return empty }
            index[vertex] = order.count
            order.append(vertex)
        }

        // Every parent precedes its children, even in a noncontiguous order.
        var depth = Array(repeating: 0, count: order.count)
        var parents = Array(order.indices)
        var height = 0
        for (i, vertex) in order.enumerated() {
            guard !cancellation.hasRunOut else { return empty }
            for child in tree.children(of: vertex) {
                guard !cancellation.hasRunOut, let j = index[child] else { return empty }
                parents[j] = i
                depth[j] = depth[i] + 1
                height = max(height, depth[j])
            }
        }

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
        return Self(vertices: order, ranks: index, depths: depth, jumps: rows)
    }

    private func lift(_ rank: Int, by steps: Int) -> Int {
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
    public func parent(of vertex: Vertex) -> Vertex? { ancestor(of: vertex, steps: 1) }

    /// Returns the vertex reached by moving the specified number of edges toward the root.
    /// Zero returns the vertex itself. Negative steps and jumps beyond the root return nil.
    /// - Complexity: O(log(steps + 2)) time.
    public func ancestor(of vertex: Vertex, steps: Int) -> Vertex? {
        guard let i = ranks[vertex], steps >= 0, steps <= depths[i] else { return nil }
        return vertices[lift(i, by: steps)]
    }

    private func commonRank(_ u: Int, _ v: Int) -> Int? {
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

    /// Returns the deepest vertex on both root paths. A vertex counts as its own ancestor here.
    /// - Complexity: O(log(h + 2)) time for tree height h.
    public func lowestCommonAncestor(of first: Vertex, and second: Vertex) -> Vertex? {
        guard let a = ranks[first], let b = ranks[second] else { return nil }
        return commonRank(a, b).map { vertices[$0] }
    }

    /// Returns the number of edges on the unique path between the vertices, ignoring direction and weights.
    /// - Complexity: O(log(h + 2)) time for tree height h.
    public func distance(from first: Vertex, to second: Vertex) -> Int? {
        guard let a = ranks[first], let b = ranks[second] else { return nil }
        guard let common = commonRank(a, b) else { return nil }
        let depth = depths[common]
        return (depths[a] - depth) + (depths[b] - depth)
    }

    /// Returns the vertex after `offset` hops along the unique path, ignoring direction.
    /// Zero selects the source. Returns nil outside the path or across components.
    /// - Complexity: O(log(h + 2)) time for height h, without constructing the path.
    public func vertex(at offset: Int, from source: Vertex, to destination: Vertex) -> Vertex? {
        guard offset >= 0, let a = ranks[source], let b = ranks[destination],
            let common = commonRank(a, b)
        else { return nil }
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
    /// therefore use the same index as a bidirectional tree.
    /// - Complexity: O(V log(h + 2)) expected time and space for height h.
    public func ancestorIndex() -> AncestorIndex<VertexDescriptor> {
        AncestorIndex.build(self)
    }
}
