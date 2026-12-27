#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    private struct Eligibility: BipartiteGraph, VertexListGraph, IncidenceGraph {
        let choices: [[Int]]
        let slots: Int
        var vertexCount: Int { choices.count + slots }
        func vertices() -> Range<Int> { 0 ..< vertexCount }
        func leftPartition() -> Range<Int> { choices.indices }
        func rightPartition() -> Range<Int> { choices.count ..< vertexCount }
        func partition(of v: Int) -> BipartitePartition? { vertices().contains(v) ? (v < choices.count ? .left : .right) : nil }
        func outgoingEdges(of v: Int) -> [SimpleEdge<Int>] {
            guard leftPartition().contains(v) else { return [] }
            return choices[v].map { SimpleEdge(source: v, destination: choices.count + $0) }
        }
        func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
        func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
        func outDegree(of v: Int) -> Int { leftPartition().contains(v) ? choices[v].count : 0 }
    }

    struct PartnerMapTests {
        private struct Pairs<G: BipartiteGraph<Int, SimpleEdge<Int>> & IncidenceGraph & VertexListGraph>: MatchingAlgorithm {
            typealias Graph = G
            typealias Event = Int
            let result: MatchingResult<Int, SimpleEdge<Int>>

            func maximumMatching(in graph: G, observation: AlgorithmObservation<Int>?) -> MatchingResult<Int, SimpleEdge<Int>> {
                observation?.receive(result.matchingSize)
                return result
            }
        }

        private struct GeneralPairs<G: IncidenceGraph<Int, SimpleEdge<Int>> & VertexListGraph>: GeneralMatchingAlgorithm {
            typealias Graph = G
            typealias Event = Int
            let result: GeneralMatchingResult<Int, SimpleEdge<Int>>

            func maximumMatching(in graph: G, observation: AlgorithmObservation<Int>?) -> GeneralMatchingResult<Int, SimpleEdge<Int>> {
                observation?.receive(result.matchingSize)
                return result
            }
        }

        @Test(arguments: [false, true])
        func cancelledPartnerCopySkipsTheStrategy(general: Bool) async throws {
            try await Task {
                let jobs = Eligibility(choices: [[0]], slots: 1)
                let edge = SimpleEdge(source: 0, destination: 1)
                let matching = try #require(MatchingResult(matchingEdges: [edge], in: jobs))
                let pairs = GeneralMatchingResult(vertices: [0, 1], pairs: [(0, 1, edge)])
                var events: [Int] = []
                var output = IndexedPropertyMap<Int, Int?>(count: 2, repeating: 9)
                func run<G: BipartiteGraph<Int, SimpleEdge<Int>> & IncidenceGraph & VertexListGraph>(_ graph: G) -> Int {
                    if general {
                        let strategy = GeneralPairs<G>(result: pairs).observing { events.append($0) }
                        return graph.maximumMatching(storingPartnersIn: &output, using: strategy)
                    }
                    let strategy = Pairs<G>(result: matching).observing { events.append($0) }
                    return graph.maximumMatching(storingPartnersIn: &output, using: strategy)
                }

                let view = try jobs.withTaskCancellation { $0 }
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(run(view) == 0)
                #expect(events.isEmpty)
                #expect(output[0] == 9 && output[1] == 9)
                #expect(run(jobs) == 1)
                #expect(events == [1])
                #expect(output[0] == 1 && output[1] == 0)
            }.value
        }

        @Test func reroutesAnExistingPairOnOneWayEligibilityEdges() {
            let shifts = Eligibility(choices: [[0, 1], [0]], slots: 2)
            let result = shifts.maximumMatching(using: .hopcroftKarp())
            #expect(result.matchingSize == 2)
            #expect(Set(result.matchingEdges) == [SimpleEdge(source: 0, destination: 3), SimpleEdge(source: 1, destination: 2)])
            #expect(result.partner(of: 0) == 3 && result.partner(of: 2) == 1)

            var paths: [[SimpleEdge<Int>]] = []
            let observed = HopcroftKarp<Eligibility>().observing(HopcroftKarp<Eligibility>.EventCases.augmentingPathFound) { paths.append($0) }
            var partners = IndexedPropertyMap(count: 4, repeating: Int?.some(99))
            let filled = shifts.maximumMatching(storingPartnersIn: &partners, using: observed)
            #expect(filled == 2)
            #expect(shifts.vertices().allSatisfy { partners[$0] == result.partner(of: $0) })
            #expect(paths.last == [SimpleEdge(source: 1, destination: 2), SimpleEdge(source: 0, destination: 2), SimpleEdge(source: 0, destination: 3)])
        }

        @Test func matchesExhaustiveOptimumOnEveryThreeByThreeGraph() {
            for mask in 0 ..< 512 {
                let choices = (0 ..< 3).map { i in (0 ..< 3).filter { mask & (1 << (3 * i + $0)) != 0 } }
                let graph = Eligibility(choices: choices, slots: 3)
                func best(from left: Int, used: Int) -> Int {
                    guard left < choices.count else { return 0 }
                    var count = best(from: left + 1, used: used)
                    for right in choices[left] where used & (1 << right) == 0 {
                        count = max(count, 1 + best(from: left + 1, used: used | (1 << right)))
                    }
                    return count
                }
                var partners = IndexedPropertyMap(count: 6, repeating: Int?.some(99))
                let filled = graph.maximumMatching(storingPartnersIn: &partners)
                #expect(filled == best(from: 0, used: 0))
                #expect(graph.vertices().compactMap { partners[$0] }.count == 2 * filled)
                for left in graph.leftPartition() {
                    if let right = partners[left] {
                        #expect(graph.rightPartition().contains(right) && choices[left].contains(right - choices.count))
                        #expect(partners[right] == left)
                    }
                }
            }
        }
    }
#endif
