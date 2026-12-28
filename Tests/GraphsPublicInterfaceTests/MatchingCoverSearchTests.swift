import Graphs
import Testing

struct MatchingCoverSearchTests {
    private final class Trace {
        var finishedRows = 0
        var interrupt = false
        var jobs: Set<Int> = []
        var laterWorkers = 0
        var laterPartnerChecks = 0
    }

    private struct Key: Hashable {
        let id: Int
        let trace: Trace

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.id == rhs.id else { return false }
            if lhs.id >= 64, Task.isCancelled { lhs.trace.laterPartnerChecks += 1 }
            return true
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(id)
            // Measure only the search over saved offers, after every incidence row closed.
            guard trace.finishedRows == 128 else { return }
            // A single Set insertion may hash the same job more than once.
            if id < 64, Task.isCancelled { trace.laterWorkers += 1 }
            if id >= 64 {
                trace.jobs.insert(id)
                if trace.interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
    }

    private struct Jobs: BipartiteGraph, IncidenceGraph {
        let trace = Trace()
        let sharedJob: Bool

        func key(_ id: Int) -> Key { Key(id: id, trace: trace) }
        func leftPartition() -> [Key] { (0 ..< 64).map(key) }
        func rightPartition() -> [Key] { (64 ..< 128).map(key) }
        func partition(of vertex: Key) -> BipartitePartition? { vertex.id < 64 ? .left : .right }
        func source(of edge: Int) -> Key? { key(edge) }
        func destination(of edge: Int) -> Key? { key(sharedJob ? 64 : edge + 64) }
        func outDegree(of vertex: Key) -> Int { vertex.id < 64 ? 1 : 0 }
        func outgoingEdges(of vertex: Key) -> AnyIterator<Int> {
            var offer: Int? = vertex.id < 64 ? vertex.id : nil
            return AnyIterator {
                defer { offer = nil }
                if offer == nil { trace.finishedRows += 1 }
                return offer
            }
        }
    }

    @Test func cancellationAtTheFirstJobStopsTheRemainingSearch() async throws {
        try await Task {
            let graph = Jobs(sharedJob: true)
            let saved = try #require(MatchingResult(matchingEdges: [0], in: graph))
            graph.trace.interrupt = true
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { try saved.verify(in: $0) }
            }
            #expect(graph.trace.jobs == [64])
            #expect(graph.trace.laterPartnerChecks == 0)
            #expect(graph.trace.laterWorkers == 0)
            #expect(try saved.verify(in: Jobs(sharedJob: true)).map(\.id) == [64])
        }.value
    }

    @Test func oneFreeJobAlreadyProvesAnAugmentingPath() throws {
        let graph = Jobs(sharedJob: false)
        let saved = try #require(MatchingResult(matchingEdges: [], in: graph))
        #expect(throws: VerificationError.augmentingPath) { try saved.verify(in: graph) }
        #expect(graph.trace.finishedRows == 128)
        #expect(graph.trace.jobs.count == 1)
    }
}
