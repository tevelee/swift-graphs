import Graphs
import Testing

struct SnapshotIndexCancellationTests {
    enum Stop: CaseIterable {
        case destination, membership, edge
    }

    private struct Key: Hashable {
        let id: Int
        let input: Input

        func hash(into hasher: inout Hasher) {
            input.touch(id)
            hasher.combine(id)
        }

        static func == (lhs: Self, rhs: Self) -> Bool {
            if lhs.id == rhs.id { lhs.input.touch(lhs.id) }
            return lhs.id == rhs.id
        }
    }

    private final class Input: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Key
        typealias EdgeDescriptor = Key

        var stop: Stop?
        var reading = false
        var interruptedKey: Int?
        var late: [Int] = []

        func key(_ id: Int) -> Key { Key(id: id, input: self) }
        func vertices() -> [Key] { [key(0), key(1)] }
        func outgoingEdges(of vertex: Key) -> [Key] { vertex.id == 0 ? [key(2)] : [] }
        func source(of edge: Key) -> Key? { key(0) }
        func destination(of edge: Key) -> Key? {
            reading = true
            if stop == .destination { withUnsafeCurrentTask { $0?.cancel() } }
            return key(1)
        }

        func touch(_ id: Int) {
            guard reading else { return }
            // One dictionary insertion can hash the same key more than once.
            // Check that no subsequent index operation starts.
            if Task.isCancelled {
                if id != interruptedKey { late.append(id) }
                return
            }
            if (id == 1 && stop == .membership) || (id == 2 && stop == .edge) {
                interruptedKey = id
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func anInterruptedIncidenceSkipsTheNextIndexWrite(_ stop: Stop) async throws {
        let input = Input()
        let checked = try input.withTaskCancellation { $0 }
        input.stop = stop
        await Task { @MainActor in
            let snapshot = checked.snapshot()
            #expect(Task.isCancelled)
            #expect(snapshot.vertexCount == 0)
            #expect(snapshot.edgeCount == 0)
            #expect(input.late.isEmpty)
        }.value
        input.stop = nil
        let retry = checked.snapshot(reachableFrom: [input.key(0)])
        #expect(retry.vertexCount == 2)
        #expect(retry.edgeCount == 1)
        #expect(retry.destination(of: input.key(2)) == input.key(1))
    }
}
