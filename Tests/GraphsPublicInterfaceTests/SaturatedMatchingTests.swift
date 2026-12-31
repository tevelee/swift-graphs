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

    // Worker 0 has alternating offers for jobs 3 and 4. Workers 1 and 2 can
    // only take job 4. The number of shifts does not change that shortage.
    private struct Shifts: IncidenceGraph, BipartiteGraph {
        let count: Int
        let counter = Counter()

        func leftPartition() -> [Vertex] { [Vertex(0), Vertex(1), Vertex(2)] }
        func rightPartition() -> [Vertex] { [Vertex(3), Vertex(4)] }
        func partition(of vertex: Vertex) -> BipartitePartition? { vertex.id < 3 ? .left : .right }
        func outgoingEdges(of vertex: Vertex) -> Range<Int> {
            switch vertex.id {
                case 0: 0 ..< count
                case 1: count ..< count + 1
                case 2: count + 1 ..< count + 2
                default: 0 ..< 0
            }
        }

        func source(of edge: Int) -> Vertex? { Vertex(edge < count ? 0 : edge - count + 1) }
        func destination(of edge: Int) -> Vertex? {
            Vertex(edge < count && edge.isMultiple(of: 2) ? 3 : 4, tracking: counter)
        }
    }

    @Test(arguments: [32, 4096])
    func parallelShiftsKeepOneNeighborPerPair(count: Int) throws {
        let saved = try #require(MatchingResult(matchingEdges: [count - 2, count], in: Shifts(count: count)))
        let shifts = Shifts(count: count)
        let cover = try saved.verify(in: shifts)
        #expect(cover == [Vertex(0), Vertex(4)])
        #expect(shifts.counter.reads == count + 2)
        // Four distinct pairs and the endpoint currently being checked.
        #expect(shifts.counter.peak <= 5)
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
