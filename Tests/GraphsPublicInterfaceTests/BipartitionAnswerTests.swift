import Graphs
import Testing

struct BipartitionAnswerTests {
    @Test func aSavedSplitCanBeCheckedWithoutUnpackingIt() throws {
        var subjects = InlineGraph(edges: [(0, 1), (2, 1)])
        let sides = try #require(subjects.bipartition())
        try subjects.verify(bipartition: sides)

        subjects.addEdge(from: 2, to: 0)
        #expect(throws: VerificationError.invalidPartition) { try subjects.verify(bipartition: sides) }
        try subjects.verify(oddCycle: [0, 1, 2])
    }

    @Test func eitherSideCanBeASinglePassSequence() throws {
        let path = InlineGraph(edges: [(0, 1), (2, 1), (2, 3)])
        try path.verify(bipartition: (left: AnyIterator([0, 2].makeIterator()), right: Set([1, 3])))
        try path.verify(bipartition: (stride(from: 0, to: 4, by: 2), AnyIterator([1, 3].makeIterator())))
        let empty = InlineGraph<Int, SimpleEdge<Int>>()
        try empty.verify(bipartition: ([], []))
    }

    @Test func callersCanSelectEitherVerifierByLabel() throws {
        let graph = InlineGraph(edges: [(0, 1)])
        let check: ((left: [Int], right: [Int])) throws -> Void = graph.verify(bipartition:)
        let reject = graph.verify(oddCycle:)
        try check(([0], [1]))
        #expect(throws: VerificationError.invalidCycle) { try reject([0]) }
    }
}
