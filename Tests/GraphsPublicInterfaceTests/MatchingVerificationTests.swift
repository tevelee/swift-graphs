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

    private struct Offer: EdgeProtocol, Equatable {
        let source: Int
        let destination: Int
        let shift: String
    }

    @Test func equatableOffersDistinguishParallelShifts() throws {
        let morning = Offer(source: 2, destination: 0, shift: "morning")
        let evening = Offer(source: 2, destination: 0, shift: "evening")
        let other = Offer(source: 1, destination: 3, shift: "morning")
        let offers = InlineGraph(edges: [morning, evening, morning, other])
        let jobs = try #require(offers.bipartiteView { $0 < 2 ? .left : .right })
        let selected = try #require(MatchingResult(matchingEdges: [other, evening], in: jobs))
        #expect(try selected.verify(in: jobs) == [0, 1])

        // Repeating another shift for the same endpoints cannot replace the selected one.
        let reduced = InlineGraph(edges: [morning, morning, other])
        let changed = try #require(reduced.bipartiteView { $0 < 2 ? .left : .right })
        #expect(throws: VerificationError.invalidMatching) { try selected.verify(in: changed) }
        let partial = try #require(MatchingResult(matchingEdges: [morning], in: changed))
        #expect(throws: VerificationError.augmentingPath) { try partial.verify(in: changed) }
    }

    @Test func twoUnmatchedWorkersExposeDifferentShortages() throws {
        let input = InlineGraph(edges: [(5, 0), (1, 6), (7, 2), (3, 5), (6, 4), (5, 3)])
        let jobs = try #require(input.bipartiteView { $0 < 5 ? .left : .right })
        let selected = input.edges().filter { $0.source < 3 || $0.destination < 3 }
        let saved = try #require(MatchingResult(matchingEdges: selected, in: jobs))
        // Workers 3 and 4 reach different jobs. Worker 2 has job 7 to themselves.
        #expect(try saved.verify(in: jobs) == [2, 5, 6])
    }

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
