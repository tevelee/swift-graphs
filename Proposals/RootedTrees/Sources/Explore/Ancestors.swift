import Graphs

// Row i jumps 2^i edges toward the root. Queries only retain the tables.
struct AncestorIndex<Vertex: Hashable> {
    private let ranks: [Vertex: Int]
    private let vertices: [Vertex]
    private let depths: [Int]
    private let jumps: [[Int]]

    fileprivate init<T: Tree & TopologicallyOrderedGraph>(_ tree: T) where T.VertexDescriptor == Vertex {
        let order = Array(tree.topologicalOrder)
        let index = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        var depth = Array(repeating: 0, count: order.count)
        var parents = Array(order.indices)
        for (i, vertex) in order.enumerated() {
            for child in tree.children(of: vertex) {
                let j = index[child]!
                parents[j] = i
                depth[j] = depth[i] + 1
            }
        }

        // The root points to itself internally. Public jumps check the actual depth.
        var rows = [parents]
        let height = depth.max()!
        var span = 1
        while span <= height / 2 {
            let previous = rows.last!
            rows.append(previous.map { previous[$0] })
            span *= 2
        }
        vertices = order
        ranks = index
        depths = depth
        jumps = rows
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

    func parent(of v: Vertex) -> Vertex? { ancestor(of: v, steps: 1) }

    func ancestor(of v: Vertex, steps: Int) -> Vertex? {
        guard let i = ranks[v], steps >= 0, steps <= depths[i] else { return nil }
        return vertices[lift(i, by: steps)]
    }

    private func commonRank(_ u: Int, _ v: Int) -> Int {
        let level = min(depths[u], depths[v])
        var a = lift(u, by: depths[u] - level)
        var b = lift(v, by: depths[v] - level)
        if a == b { return a }
        for row in jumps.reversed() where row[a] != row[b] {
            a = row[a]
            b = row[b]
        }
        return jumps[0][a]
    }

    func lowestCommonAncestor(of u: Vertex, and v: Vertex) -> Vertex? {
        guard let a = ranks[u], let b = ranks[v] else { return nil }
        return vertices[commonRank(a, b)]
    }

    func distance(from u: Vertex, to v: Vertex) -> Int? {
        guard let a = ranks[u], let b = ranks[v] else { return nil }
        return depths[a] + depths[b] - 2 * depths[commonRank(a, b)]
    }
}

extension Tree where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    func ancestorIndex() -> AncestorIndex<VertexDescriptor> { AncestorIndex(self) }
}
