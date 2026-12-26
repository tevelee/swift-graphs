import Graphs
import Testing

struct DescriptorIndexCancellationTests {
    enum Stop: CaseIterable, Sendable {
        case before, next, hash, lastHash
    }

    private final class Key: Hashable {
        let id: Int
        var onHash: (() -> Void)?

        init(_ id: Int) { self.id = id }
        static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            onHash?()
            hasher.combine(id)
        }
    }

    private final class Listing: VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Key
        typealias EdgeDescriptor = Key
        let keys = (0 ..< 128).map(Key.init)
        var opens = 0
        var reads = 0
        var cancelOnRead = false

        var vertexCount: Int { keys.count }
        var edgeCount: Int { keys.count }
        func vertices() -> AnyIterator<Key> { listing() }
        func edges() -> AnyIterator<Key> { listing() }

        private func listing() -> AnyIterator<Key> {
            opens += 1
            var iterator = keys.makeIterator()
            return AnyIterator {
                guard let key = iterator.next() else { return nil }
                self.reads += 1
                if self.cancelOnRead && key.id == 64 { withUnsafeCurrentTask { $0?.cancel() } }
                return key
            }
        }
    }

    @Test(arguments: Stop.allCases, [true, false])
    func discardInterruptedIndex(stop: Stop, vertices: Bool) async throws {
        try await Task {
            let graph = Listing()
            let checked = try graph.withTaskCancellation { $0 }
            switch stop {
                case .before: withUnsafeCurrentTask { $0?.cancel() }
                case .next: graph.cancelOnRead = true
                case .hash: graph.keys[64].onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                case .lastHash: graph.keys.last?.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
            }

            let index = vertices ? checked.vertexIndex() : checked.edgeIndex()
            #expect(Task.isCancelled)
            #expect(index.descriptors.isEmpty)
            #expect(graph.opens == (stop == .before ? 0 : 1))
            switch stop {
                case .before: #expect(graph.reads == 0)
                case .next, .hash: #expect(graph.reads == 65)
                case .lastHash: #expect(graph.reads == graph.keys.count)
            }

            let ordinary = vertices ? graph.vertexIndex() : graph.edgeIndex()
            #expect(ordinary.descriptors.elements == graph.keys)
        }.value
    }
}
