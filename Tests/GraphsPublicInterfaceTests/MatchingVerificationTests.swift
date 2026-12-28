import Graphs
import Testing

struct MatchingVerificationTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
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
    #endif

    @Test func aSurvivingParallelEdgeCannotCertifyARemovedEdge() throws {
        var graph = KeyedGraph<Int, NoValue, Int>()
        graph.addVertex(0)
        graph.addVertex(1)
        let selected = graph.addEdge(from: 1, to: 0, value: 3)
        let other = graph.addEdge(from: 1, to: 0, value: 7)
        let original = try #require(graph.bipartiteView { $0 == 0 ? .left : .right })
        let saved = try #require(MatchingResult(matchingEdges: [selected], in: original))
        let retained = try #require(MatchingResult(matchingEdges: [other], in: original))

        graph.remove(edge: selected)
        let edited = try #require(graph.bipartiteView { $0 == 0 ? .left : .right })
        #expect(throws: VerificationError.invalidMatching) { try saved.verify(in: edited) }
        #expect(try retained.verify(in: edited) == [0])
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

    private struct Applicant: Hashable {
        let id: Int
        var onMatch: (() -> Void)?

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.id == rhs.id else { return false }
            lhs.onMatch?()
            rhs.onMatch?()
            return true
        }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    @Test func interruptedPartitionComparisonStopsAtThatVertex() async throws {
        try await Task {
            let edges: [SimpleEdge<Applicant>] = []
            let people = (0 ..< 32).map { Applicant(id: $0) }
            var compared: Set<Int> = []
            var checking = false
            let originals = people.map { person in
                Applicant(
                    id: person.id,
                    onMatch: {
                        guard checking else { return }
                        compared.insert(person.id)
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                )
            }
            let original = InlineGraph(vertices: originals, edges: edges)
            let current = InlineGraph(vertices: people, edges: edges)
            let before = try #require(original.bipartiteView { $0.id < 16 ? .left : .right })
            let after = try #require(current.bipartiteView { $0.id < 16 ? .left : .right })
            let saved = try #require(MatchingResult(matchingEdges: [], in: before))
            checking = true
            let completed = try? after.withTaskCancellation { view in
                #expect(throws: CancellationError.self) { try saved.verify(in: view) }
                return true
            }
            #expect(completed == nil)
            #expect(compared.count == 1)
        }.value
    }

    @Test func swappingIsolatesChangesTheSavedPartitions() throws {
        let edges: [SimpleEdge<Int>] = []
        let graph = InlineGraph(vertices: [0, 1, 2, 3], edges: edges)
        let before = try #require(graph.bipartiteView { $0 < 2 ? .left : .right })
        let after = try #require(graph.bipartiteView { $0.isMultiple(of: 2) ? .left : .right })
        let saved = try #require(MatchingResult(matchingEdges: [], in: before))
        #expect(try saved.verify(in: before).isEmpty)
        #expect(throws: VerificationError.invalidMatching) { try saved.verify(in: after) }
    }
}
