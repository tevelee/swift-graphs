import Graphs

// Query the same rooted tree many times. Table row i jumps 2^i edges toward the root.
struct AncestorIndex<Base: IncidenceGraph> where Base.VertexDescriptor: Hashable {
    typealias V = Base.VertexDescriptor
    private let tree: RootedTree<Base>
    private let ranks: [V: Int]
    private let vertices: [V]
    private let jumps: [[Int]]
    fileprivate init(_ t: RootedTree<Base>) {
        let vs = Array(t.vertices())
        let index = Dictionary(uniqueKeysWithValues: vs.enumerated().map { ($1, $0) })
        var rows = [vs.map { index[t.parent(of: $0) ?? t.root]! }]
        let height = vs.map { t.depth(of: $0)! }.max()!
        var span = 1
        while span <= height / 2 {
            let previous = rows.last!
            rows.append(previous.map { previous[$0] })
            span *= 2
        }
        tree = t
        vertices = vs
        ranks = index
        jumps = rows
    }
    func ancestor(of v: V, steps: Int) -> V? {
        guard var i = ranks[v], steps >= 0, steps <= tree.depth(of: v)! else { return nil }
        var k = steps
        var bit = 0
        while k != 0 {
            if k & 1 == 1 { i = jumps[bit][i] }
            k >>= 1
            bit += 1
        }
        return vertices[i]
    }
    func lowestCommonAncestor(of u: V, and v: V) -> V? {
        guard var a = ranks[u], ranks[v] != nil else { return nil }
        if u == v || tree.isAncestor(u, of: v) { return u }
        for row in jumps.reversed() {
            let candidate = vertices[row[a]]
            if candidate != v && !tree.isAncestor(candidate, of: v) { a = row[a] }
        }
        return vertices[jumps[0][a]]
    }
    func distance(from a: V, to b: V) -> Int? {
        guard let common = lowestCommonAncestor(of: a, and: b) else { return nil }
        return tree.depth(of: a)! + tree.depth(of: b)! - 2 * tree.depth(of: common)!
    }
}
extension RootedTree {
    func ancestorIndex() -> AncestorIndex<Base> { AncestorIndex(self) }
}
