import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    struct MatchingVerificationTests {
        @Test func equalCoverProvesOptimalityAndExplainsShortage() throws {
            let input = InlineGraph(edges: [(0, 3), (3, 1), (2, 4), (0, 3)])
            let jobs = try #require(input.bipartiteView { $0 < 3 ? .left : .right })
            let matching = jobs.maximumMatching()
            let cover = try matching.verify(in: jobs)
            #expect(cover.count == matching.matchingSize)
            #expect(input.edges().allSatisfy { cover.contains($0.source) || cover.contains($0.destination) })
            #expect(Set(jobs.leftPartition()).subtracting(cover) == [0, 1])
            #expect(Set(jobs.rightPartition()).intersection(cover) == [3])
        }

        @Test func maximalCanStillHaveAnAugmentingPath() throws {
            let input = InlineGraph(edges: [(0, 2), (1, 2), (3, 0)])
            let jobs = try #require(input.bipartiteView { $0 < 2 ? .left : .right })
            let short = try #require(MatchingResult(matchingEdges: [input.edges()[0]], in: jobs))
            #expect(throws: VerificationError.augmentingPath) { _ = try short.verify(in: jobs) }
            let other = InlineGraph(edges: [(0, 3), (1, 2)])
            let changed = try #require(other.bipartiteView { $0 < 2 ? .left : .right })
            #expect(throws: VerificationError.invalidMatching) { _ = try short.verify(in: changed) }
        }
    }
#endif
