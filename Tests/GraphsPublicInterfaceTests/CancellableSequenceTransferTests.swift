import Graphs
import Testing

struct CancellableSequenceTransferTests {
    private enum Stage: Sendable { case listing, iterator, neither }

    private final class LocalGraph: VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var interrupt: Stage = .neither

        func vertices() -> Listing {
            if interrupt == .listing { withUnsafeCurrentTask { $0?.cancel() } }
            return Listing(interrupt: interrupt)
        }

        var vertexCount: Int { 2 }
    }

    private struct Listing: Sequence, Sendable {
        let interrupt: Stage

        func makeIterator() -> Range<Int>.Iterator {
            if interrupt == .iterator { withUnsafeCurrentTask { $0?.cancel() } }
            return (0 ..< 2).makeIterator()
        }
    }

    @Test func cancellationDuringListingDiscardsTheSequence() async throws {
        let vertices = try await Task.detached {
            let graph = LocalGraph()
            graph.interrupt = .listing
            let view = try graph.withTaskCancellation { $0 }
            let listing = view.vertices()
            #expect(Task.isCancelled)
            return listing
        }.value
        #expect(Array(vertices).isEmpty)
        #expect(!vertices.contains(0))
    }

    @Test func cancellationDuringIteratorCreationDiscardsTheCursor() async throws {
        let graph = LocalGraph()
        graph.interrupt = .iterator
        let vertices = try graph.withTaskCancellation { $0.vertices() }
        var cursor = await Task.detached {
            let iterator = vertices.makeIterator()
            #expect(Task.isCancelled)
            return iterator
        }.value
        #expect(cursor.next() == nil)
        #expect(!Task.isCancelled)
    }

    @Test func cancellationOnlyExhaustsTheCopyThatObservedIt() async throws {
        let vertices = try LocalGraph().withTaskCancellation { $0.vertices() }
        var cursor = vertices.makeIterator()
        #expect(cursor.next() == 0)
        var stopped = await Task.detached { [cursor] in
            var copy = cursor
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(copy.next() == nil)
            return copy
        }.value
        #expect(stopped.next() == nil)
        #expect(cursor.next() == 1)
        #expect(Array(vertices) == [0, 1])
    }
}
