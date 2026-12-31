import Graphs
import Testing

struct SavedOfferCancellationTests {
    private final class Trace {
        var checkingOffer = false
        var interruptAt: Int?
        var lookups: [Int] = []
        var comparisons = 0
    }

    private struct Key: Hashable {
        let id: Int
        let saved: Bool
        let trace: Trace

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.id == rhs.id else { return false }
            if lhs.saved != rhs.saved, lhs.trace.checkingOffer {
                lhs.trace.lookups.append(lhs.id)
                if lhs.trace.interruptAt == lhs.id { withUnsafeCurrentTask { $0?.cancel() } }
            }
            return true
        }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    private struct Offer: Equatable {
        let trace: Trace

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.trace.comparisons += 1
            return true
        }
    }

    private struct Jobs: BipartiteGraph, IncidenceGraph {
        let trace: Trace
        let saved: Bool
        var worker: Key { Key(id: 0, saved: saved, trace: trace) }
        var job: Key { Key(id: 1, saved: saved, trace: trace) }
        func leftPartition() -> [Key] { [worker] }
        func rightPartition() -> [Key] { [job] }
        func partition(of vertex: Key) -> BipartitePartition? { vertex == worker ? .left : .right }
        func outgoingEdges(of vertex: Key) -> [Offer] { vertex == worker ? [Offer(trace: trace)] : [] }
        func source(of edge: Offer) -> Key? { worker }
        func destination(of edge: Offer) -> Key? {
            trace.checkingOffer = !saved
            return job
        }
    }

    @Test(arguments: [0, 1])
    func interruptedEndpointSkipsLaterLookupsAndTheOffer(endpoint: Int) async throws {
        try await Task {
            let trace = Trace()
            let original = Jobs(trace: trace, saved: true)
            let current = Jobs(trace: trace, saved: false)
            let result = try #require(MatchingResult(matchingEdges: [Offer(trace: trace)], in: original))
            trace.interruptAt = endpoint
            #expect(throws: CancellationError.self) {
                try current.withTaskCancellation { try result.verify(in: $0) }
            }
            #expect(trace.lookups == Array(0 ... endpoint))
            #expect(trace.comparisons == 0)

            trace.checkingOffer = false
            trace.comparisons = 0
            #expect(try result.verify(in: current) == [current.worker])
            #expect(trace.comparisons == 1)
        }.value
    }
}
