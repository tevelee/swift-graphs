import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    struct SpecializedStorageLifetimeTests {
        private final class Stop: Hashable {
            static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        // Retiring both ends must release them without waiting for another insertion.
        private func checkRetirement<S: EdgeStorage>(_ initial: S) where S.Vertex == Stop {
            var storage = initial
            let survivor = Stop()
            let live = storage.addEdge(from: survivor, to: survivor)
            weak var source: Stop?
            weak var destination: Stop?
            do {
                let a = Stop()
                let b = Stop()
                source = a
                destination = b
                let first = storage.addEdge(from: a, to: b)
                let second = storage.addEdge(from: a, to: b)
                let loop = storage.addEdge(from: a, to: a)
                storage.remove(edge: first)
                storage.remove(edge: loop)
                #expect(storage.endpoints(of: second)?.destination === b)
                storage.remove(edge: second)
                storage.removeIsolatedVertex(a)
                storage.removeIsolatedVertex(b)
            }
            #expect(source == nil)
            #expect(destination == nil)
            #expect(Array(storage.edges()) == [live])
            #expect(storage.endpoints(of: live)?.source === survivor)
        }

        private func checkOptionalEndpoints<S: EdgeStorage>(_ initial: S) where S.Vertex == Int? {
            var storage = initial
            let edge = storage.addEdge(from: nil, to: 1)
            let loop = storage.addEdge(from: nil, to: nil)
            storage.remove(edge: edge)
            #expect(storage.endpoints(of: edge) == nil)
            #expect(Array(storage.outgoingEdges(of: nil)) == [loop])
            #expect(Array(storage.incomingEdges(of: nil)) == [loop])
            #expect(storage.endpoints(of: loop) != nil)
            let replacement = storage.addEdge(from: 2, to: nil)
            #expect(replacement == edge)
            #expect(Set(storage.incomingEdges(of: nil)) == [loop, replacement])
            #expect(storage.inDegree(of: 1) == 0)
        }

        @Test func coordinateSlotsReleaseRetiredEndpoints() {
            checkRetirement(COOEdgeStorage())
            checkRetirement(COOEdgeStorage().cacheInOutEdges())
            checkOptionalEndpoints(COOEdgeStorage())
        }

        @Test func compressedRowsReleaseRetiredEndpoints() {
            checkRetirement(CSREdgeStorage())
            checkRetirement(CSREdgeStorage().cacheInOutEdges())
            checkOptionalEndpoints(CSREdgeStorage())
        }
    }
#endif
