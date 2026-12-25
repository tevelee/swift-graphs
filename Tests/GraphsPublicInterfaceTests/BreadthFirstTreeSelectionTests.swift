import Graphs
import Testing

struct BreadthFirstTreeSelectionTests {
    private final class Key: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }
    }

    enum Projection: CaseIterable {
        case vertices, edges, arrivals
    }

    @Test(arguments: Projection.allCases, [false, true])
    func routeSelectsOneTree(_ projection: Projection, otherRoot: Bool) async throws {
        try await Task {
            typealias Graph = InlineGraph<Key, SimpleEdge<Key>>
            let first = Key()
            let second = Key()
            let end = Key()
            let graph = Graph(edges: [(first, end), (second, Key())])
            var retained: BreadthFirstSearchVisits<Graph>.Visit?
            let strategy = BreadthFirstSearch<Graph>().allowingTraversal { step in
                if step.from === second { retained = step.context }
                return true
            }
            _ = Array(graph.search(fromAnyOf: [first, second], using: strategy))
            let snapshot = try #require(retained)
            let destination = otherRoot ? end : second
            let view = try graph.withTaskCancellation { $0 }

            func read() -> [Key] {
                switch projection {
                    case .vertices: snapshot.vertices(to: destination, in: view)
                    case .edges: snapshot.edges(to: destination, in: view).map(\.destination)
                    case .arrivals: snapshot.path(to: destination, in: view).map(\.vertex)
                }
            }

            // Selecting a chain and reading its first edge should use no more
            // destination lookups than the direct predecessor query.
            var hashes = 0
            destination.onHash = { hashes += 1 }
            _ = snapshot.predecessorEdge(of: destination)
            let budget = hashes
            hashes = 0
            let root = otherRoot ? first : second
            let expected = (projection == .vertices ? [root] : []) + (otherRoot ? [end] : [])
            #expect(read() == expected)
            #expect(hashes <= budget)

            hashes = 0
            destination.onHash = {
                hashes += 1
                withUnsafeCurrentTask { $0?.cancel() }
            }
            #expect(read().isEmpty)
            #expect(Task.isCancelled && hashes == 1)
            hashes = 0
            #expect(read().isEmpty)
            #expect(hashes == 0)
        }.value
    }
}
