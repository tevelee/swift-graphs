import Graphs
import Testing

struct PartitionMatchingVerificationTests {
    private struct Shift: Equatable {
        let source: Int
        let destination: Int
    }

    private class Jobs: BipartiteGraph, IncidenceGraph {
        let left = AnyIterator([0, 1, 4].makeIterator())
        let right = AnyIterator([2, 3].makeIterator())
        let shifts: [Shift]
        var reads: [Int] = []

        init(_ shifts: [Shift]) { self.shifts = shifts }

        func leftPartition() -> AnyIterator<Int> { left }
        func rightPartition() -> AnyIterator<Int> { right }
        func partition(of vertex: Int) -> BipartitePartition? {
            switch vertex {
                case 0, 1, 4: .left
                case 2, 3: .right
                default: nil
            }
        }
        func outgoingEdges(of vertex: Int) -> [Shift] {
            reads.append(vertex)
            return shifts.filter { $0.source == vertex }
        }
        func source(of edge: Shift) -> Int? { edge.source }
        func destination(of edge: Shift) -> Int? { edge.destination }
    }

    private func cover<G: BipartiteGraph & IncidenceGraph>(
        _ result: MatchingResult<G.VertexDescriptor, G.EdgeDescriptor>,
        in graph: G
    ) throws -> Set<G.VertexDescriptor> where G.EdgeDescriptor: Equatable {
        let verify: (G) throws -> Set<G.VertexDescriptor> = result.verify(in:)
        return try verify(graph)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func solveAndVerifyWithoutASeparateVertexList() throws {
            func assign<G: BipartiteGraph & IncidenceGraph>(_ graph: G) -> MatchingResult<G.VertexDescriptor, G.EdgeDescriptor> {
                graph.maximumMatching()
            }
            let first = Shift(source: 0, destination: 2)
            let second = Shift(source: 3, destination: 1)
            let offers = [first, second, Shift(source: 0, destination: 3), Shift(source: 1, destination: 2)]
            let price = CostDefinition<Jobs, Int> { edge, _ in edge == first || edge == second ? 1 : 5 }
            let cheapest = Jobs(offers).maximumMatching(using: .hungarian(minimizing: price))
            #expect(cheapest.matchingEdges == [first, second])
            #expect(try cover(cheapest, in: Jobs(offers)) == [0, 1])
            let preferred = Jobs(offers).maximumMatching(using: .hungarian(maximizing: price))
            #expect(preferred.matchingEdges == Array(offers.suffix(2)))
            #expect(assign(Jobs(offers)).unmatchedLeftVertices == [4])

            var partners = IndexedPropertyMap(count: 5, repeating: Int?.some(99))
            let count = Jobs([first, second]).maximumMatching(storingPartnersIn: &partners)
            #expect(count == 2)
            #expect((0 ..< 5).map { partners[$0] } == [2, 3, 0, 1, nil])
        }
    #endif

    @Test func partitionsSupplyIsolatesAndBothDirections() throws {
        let first = Shift(source: 0, destination: 2)
        let second = Shift(source: 3, destination: 1)
        let selected = [first, second]
        let saved = try #require(MatchingResult(matchingEdges: selected, in: Jobs(selected)))
        let current = Jobs(selected)
        #expect(try cover(saved, in: current) == [0, 1])
        #expect(current.reads.sorted() == [0, 1, 2, 3, 4])
        #expect(throws: VerificationError.invalidMatching) { try saved.verify(in: Jobs([first])) }
        let partial = try #require(MatchingResult(matchingEdges: [first], in: Jobs(selected)))
        #expect(throws: VerificationError.augmentingPath) { try partial.verify(in: Jobs(selected)) }
        let invalid = Shift(source: 4, destination: 0)
        #expect(throws: VerificationError.invalidPartition) { try saved.verify(in: Jobs(selected + [invalid])) }
    }

    @Test func aGenericCallerStillChecksAnAvailableVertexList() throws {
        final class Listed: Jobs, VertexListGraph {
            let listing: [Int]

            init(listing: [Int]) {
                self.listing = listing
                super.init([])
            }

            func vertices() -> [Int] { listing }
        }

        let saved = try #require(MatchingResult(matchingEdges: [], in: Jobs([])))
        #expect(try cover(saved, in: Listed(listing: [0, 1, 2, 3, 4])).isEmpty)
        #expect(throws: VerificationError.invalidMatching) { try cover(saved, in: Listed(listing: [0, 1, 2, 3])) }
        #expect(throws: VerificationError.invalidMatching) { try cover(saved, in: Listed(listing: [0, 1, 2, 3, 5])) }
        #expect(throws: VerificationError.invalidPartition) { try cover(saved, in: Listed(listing: [0, 1, 2, 3, 4, 4])) }
    }
}
