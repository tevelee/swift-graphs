import Graphs
import Testing

struct FilteredKeyCancellationTests {
    private final class Key: Hashable {
        var interrupt = false

        var lateComparisons = 0

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
        }

        static func == (lhs: Key, rhs: Key) -> Bool {
            if Task.isCancelled && lhs === rhs { lhs.lateComparisons += 1 }
            if lhs.interrupt || rhs.interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return lhs === rhs
        }
    }

    enum Read: CaseIterable {
        case row, lookup, destination
    }

    @MainActor
    @Test(arguments: Read.allCases, [false, true])
    func cancellingKeyResolutionSkipsThePredicate(read: Read, chained: Bool) async throws {
        let a = Key()
        let b = Key()
        let graph = InlineGraph(edges: [(a, b)])
        let edge = SimpleEdge(source: a, destination: b)
        var calls: [Key] = []
        let first = graph.filterVertices { key in
            calls.append(key)
            return true
        }
        let view = chained ? first.filterEdges { _ in true }.filterVertices { _ in true } : first
        let checked = try view.withTaskCancellation { $0 }
        await Task { @MainActor in
            let stop = read == .row ? a : b
            stop.interrupt = true
            switch read {
                case .row: #expect(checked.outDegree(of: a) == 0)
                case .lookup: #expect(checked.edge(from: a, to: b) == nil)
                case .destination: #expect(checked.destination(of: edge) == nil)
            }
            stop.interrupt = false
            #expect(Task.isCancelled)
            #expect(!calls.contains { $0 === stop })
        }.value
        #expect(checked.outDegree(of: a) == 1)
        #expect(checked.edge(from: a, to: b) == edge)
        #expect(checked.destination(of: edge) === b)
    }

    @MainActor
    @Test func anInducedRowSkipsSelectionMembershipAfterCancellation() async throws {
        let a = Key()
        let b = Key()
        let subgraph = InlineGraph(edges: [(a, b)]).induced(by: [a, b])
        let checked = try subgraph.withTaskCancellation { $0 }
        await Task { @MainActor in
            a.interrupt = true
            #expect(checked.outDegree(of: a) == 0)
            a.interrupt = false
            #expect(Task.isCancelled)
            #expect(a.lateComparisons == 0)
        }.value
        #expect(checked.outDegree(of: a) == 1)
    }

    @MainActor
    @Test(arguments: [false, true])
    func chainedFiltersStopBetweenSelectedEndpoints(wrapFirst: Bool) async throws {
        let a = Key()
        let b = Key()
        let edge = SimpleEdge(source: a, destination: b)
        let subgraph = InlineGraph(edges: [(a, b)]).induced(by: [a, b])
        let destination: () -> Key?
        if wrapFirst {
            let checked = try subgraph.withTaskCancellation { $0 }.filterVertices { _ in true }.filterEdges { _ in true }
            destination = { checked.destination(of: edge) }
        } else {
            let view = subgraph.filterVertices { _ in true }.filterEdges { _ in true }
            let checked = try view.withTaskCancellation { $0 }
            destination = { checked.destination(of: edge) }
        }
        await Task { @MainActor in
            a.interrupt = true
            #expect(destination() == nil)
            a.interrupt = false
            #expect(Task.isCancelled)
            #expect(b.lateComparisons == 0)
        }.value
        #expect(destination() === b)
    }
}
