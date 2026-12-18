import Graphs
import Testing

struct SettledVisitCancellationTests {
    private struct Visit: SettledVisit {
        let currentVertex: Int
        let readDistance: (Int) -> Int
        var origin: Int { 0 }
        var settledPredecessor: Int? { currentVertex == 0 ? nil : currentVertex - 1 }
        var settledDistance: Int { readDistance(currentVertex) }
    }

    private static func visits(_ distance: @escaping (Int) -> Int) -> AlgorithmResults<Visit, Never> {
        AlgorithmResults { _ in
            AnyIterator((0 ..< 3).lazy.map { Visit(currentVertex: $0, readDistance: distance) }.makeIterator())
        }
    }

    @Test func readsEachFinalDistanceOnceAcrossQueries() {
        var reads: [Int] = []
        let index = Self.visits { vertex in
            reads.append(vertex)
            return vertex
        }.settledPaths()

        #expect(index.distance(to: 1) == 1)
        #expect(index.origin(of: 1) == 0)
        #expect(index.distance(to: 2) == 2)
        #expect(reads == [0, 1, 2])
    }

    @Test(arguments: [1, 2])
    func cancellingADistanceDiscardsTheInterruptedSearch(destination: Int) async {
        await Task {
            var reads: [Int] = []
            let index = Self.visits { vertex in
                reads.append(vertex)
                if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }.settledPaths()

            #expect(index.distance(to: 0) == 0)
            #expect(index.distance(to: destination) == nil)
            #expect(!index.hasReached(0))
            #expect(!index.hasReached(1))
            #expect(reads == [0, 1])
        }.value
    }
}
