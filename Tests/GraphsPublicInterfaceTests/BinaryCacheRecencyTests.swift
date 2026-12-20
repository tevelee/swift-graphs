import Graphs
import Testing

struct BinaryCacheRecencyTests {
    private final class Vertex: Hashable {
        let id: Int
        var hashes = 0
        var onHash: (() -> Void)?

        init(_ id: Int) { self.id = id }
        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) {
            hashes += 1
            onHash?()
            hasher.combine(id)
        }
    }

    @Test func refreshingAnEvictedPositionCannotPromoteItsReplacement() {
        let vertices = (0 ..< 4).map(Vertex.init)
        let first = vertices[0]
        var reads: [Int] = []
        let tree = LazyBinaryTree(root: first) { vertex in
            reads.append(vertex.id)
            return (vertex, nil)
        }.memoized(capacity: 2)
        _ = tree.leftEdge(of: first)
        _ = tree.leftEdge(of: vertices[1])
        first.hashes = 0
        first.onHash = {
            // Evict the first vertex during the recency probe, then make 1 newest.
            guard first.hashes == 2 else { return }
            first.onHash = nil
            _ = tree.leftEdge(of: vertices[2])
            _ = tree.leftEdge(of: vertices[1])
        }
        _ = tree.leftEdge(of: first)
        _ = tree.leftEdge(of: vertices[3])
        _ = tree.leftEdge(of: vertices[1])
        #expect(reads == [0, 1, 2, 3])
    }
}
