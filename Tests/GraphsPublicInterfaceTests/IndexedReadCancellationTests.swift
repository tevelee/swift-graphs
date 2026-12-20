import Graphs
import Testing

struct IndexedReadCancellationTests {
    enum Stop: CaseIterable, Sendable {
        case before, hash, comparison
    }

    private final class Vertex: Hashable {
        var stop: Stop?

        func hash(into hasher: inout Hasher) {
            if stop == .hash { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(ObjectIdentifier(self))
        }

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            if lhs.stop == .comparison { withUnsafeCurrentTask { $0?.cancel() } }
            return lhs === rhs
        }
    }

    @MainActor
    private func check(
        _ reads: [(String, () -> Int)],
        vertices: [Vertex],
        stop: Stop,
        checked: Bool
    ) async {
        for (name, read) in reads {
            let count = read()
            #expect(count > 0)
            await Task { @MainActor in
                for vertex in vertices { vertex.stop = stop }
                if stop == .before { withUnsafeCurrentTask { $0?.cancel() } }
                let actual = read()
                for vertex in vertices { vertex.stop = nil }
                #expect(Task.isCancelled, "\(name)")
                #expect(actual == (checked ? 0 : count), "\(name), checked = \(checked)")
            }.value
            #expect(read() == count)
        }
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func incomingIndexAndReversal(stop: Stop) async throws {
        let a = Vertex()
        let b = Vertex()
        let graph = WeightedGraph<Vertex, Int> { (a, b, 1) }

        func verify<G: BidirectionalGraph>(_ index: G, checked: Bool) async where G.VertexDescriptor == Vertex {
            await check(
                [
                    ("incoming", { Array(index.incomingEdges(of: b)).count }),
                    ("in-degree", { index.inDegree(of: b) }),
                    ("reversed outgoing", { Array(index.reversed().outgoingEdges(of: b)).count }),
                    ("reversed out-degree", { index.reversed().outDegree(of: b) }),
                ],
                vertices: [a, b],
                stop: stop,
                checked: checked
            )
        }
        let checked = try graph.withTaskCancellation { $0.indexingIncomingEdges() }
        await verify(checked, checked: true)
        await verify(graph.indexingIncomingEdges(), checked: false)
    }
}
