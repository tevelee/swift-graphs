import Graphs
import Testing

struct MatchingRowVerificationTests {
    private final class Offers: BipartiteGraph, IncidenceGraph {
        let row: Int
        var secondSource: Int?
        var cancelAtSource = false
        var sources: [Int] = []
        var destinations: [Int] = []

        init(row: Int) {
            self.row = row
            secondSource = row
        }

        func leftPartition() -> [Int] { [0, 1] }
        func rightPartition() -> [Int] { [2, 3] }
        func partition(of vertex: Int) -> BipartitePartition? { vertex < 2 ? .left : .right }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == row ? [0, 1, 2] : [] }

        func source(of edge: Int) -> Int? {
            sources.append(edge)
            guard edge == 1 else { return row }
            if cancelAtSource { withUnsafeCurrentTask { $0?.cancel() } }
            return secondSource
        }

        func destination(of edge: Int) -> Int? {
            destinations.append(edge)
            return row == 0 ? 2 : 0
        }
    }

    @Test(arguments: [0, 2], [0, 1])
    func checkSelectedAndUnselectedOffersInEitherDirection(row: Int, selected: Int) throws {
        let saved = try #require(MatchingResult(matchingEdges: [selected], in: Offers(row: row)))
        #expect(try saved.verify(in: Offers(row: row)) == [0])

        for source in [nil, row + 1, 42] {
            let offers = Offers(row: row)
            offers.secondSource = source
            #expect(throws: VerificationError.invalidPartition) { try saved.verify(in: offers) }
            #expect(offers.sources == [0, 1])
            #expect(offers.destinations == [0])
        }
    }

    @Test func cancelledSourceStopsBeforeDestination() async throws {
        try await Task {
            let saved = try #require(MatchingResult(matchingEdges: [1], in: Offers(row: 0)))
            let offers = Offers(row: 0)
            offers.cancelAtSource = true
            let view = try offers.withTaskCancellation { $0 }
            #expect(throws: CancellationError.self) { try saved.verify(in: view) }
            #expect(offers.sources == [0, 1])
            #expect(offers.destinations == [0])
            #expect(try saved.verify(in: offers) == [0])
        }.value
    }
}
