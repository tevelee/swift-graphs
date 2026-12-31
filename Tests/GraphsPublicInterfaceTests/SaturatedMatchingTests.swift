import Graphs
import Testing

struct SaturatedMatchingTests {
    private final class Counter {
        var live = 0
        var peak = 0
        var reads = 0
    }

    private final class Vertex: Hashable {
        let id: Int
        let counter: Counter?

        init(_ id: Int, tracking counter: Counter? = nil) {
            self.id = id
            self.counter = counter
            if let counter {
                counter.live += 1
                counter.peak = max(counter.peak, counter.live)
                counter.reads += 1
            }
        }

        deinit { counter?.live -= 1 }
        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    // One worker receives many parallel offers. Each endpoint lookup returns
    // an equal but distinct object so retaining an offer is observable.
    private struct Offers: IncidenceGraph, BipartiteGraph {
        let count: Int
        let counter = Counter()
        var invalidLast = false

        func leftPartition() -> [Vertex] { [Vertex(0)] }
        func rightPartition() -> [Vertex] { [Vertex(1), Vertex(2)] }
        func partition(of vertex: Vertex) -> BipartitePartition? { vertex.id == 0 ? .left : .right }
        func outgoingEdges(of vertex: Vertex) -> Range<Int> { 0 ..< (vertex.id == 0 ? count : 0) }
        func source(of edge: Int) -> Vertex? { Vertex(0) }
        func destination(of edge: Int) -> Vertex? {
            Vertex(invalidLast && edge == count - 1 ? 0 : 1, tracking: counter)
        }
    }

    @Test(arguments: [32, 4096])
    func aCoveredLeftSideNeedsNoCopyOfTheOffers(count: Int) throws {
        let saved = try #require(MatchingResult(matchingEdges: [0], in: Offers(count: count)))
        let offers = Offers(count: count)
        let cover = try saved.verify(in: offers)
        #expect(cover == [Vertex(0)])
        #expect(offers.counter.reads == count)
        #expect(offers.counter.peak <= 2)
        #expect(offers.counter.live == 0)
    }

    @Test func aFullMatchingStillChecksEveryOfferAndTheSelectedEdge() throws {
        let jobs = Offers(count: 4)
        let first = try #require(MatchingResult(matchingEdges: [0], in: jobs))
        let last = try #require(MatchingResult(matchingEdges: [3], in: jobs))
        #expect(throws: VerificationError.invalidPartition) {
            try first.verify(in: Offers(count: 4, invalidLast: true))
        }
        #expect(throws: VerificationError.invalidMatching) {
            try last.verify(in: Offers(count: 3))
        }
    }
}
