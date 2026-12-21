#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct PageRankMapTests {
        private final class Scores<Key: Hashable>: MutablePropertyMap {
            var values: [Key: Double] = [:]
            var writes = 0

            subscript(key: Key) -> Double {
                get { values[key, default: 0] }
                set {
                    writes += 1
                    values[key] = newValue
                }
            }
        }

        @Test func personalizationAndOutputStorageAreIndependent() throws {
            var articles = AdjacencyList()
            let hardware = articles.addVertex()
            let billing = articles.addVertex()
            let index = articles.addVertex()
            articles.addEdge(from: hardware, to: index)
            articles.addEdge(from: billing, to: index)
            var scores = Scores<AdjacencyList.VertexDescriptor>()
            let uniform = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Double>(defaultValue: 1)
            let baseline = articles.centrality(using: .pageRank())
            let uniformStatus = articles.centrality(storingIn: &scores, using: .pageRank())
            #expect(uniformStatus.converged && scores.values == baseline.values)
            let uniformInput = try articles.centrality(using: .pageRank(personalization: uniform))
            #expect(uniformInput.values == baseline.values)

            // The input and output share the same application-owned storage.
            scores.values = [hardware: 4, billing: 1]
            scores.writes = 0
            let readership = scores
            let profile = PersonalizedPageRank<AdjacencyList, Scores<AdjacencyList.VertexDescriptor>>.pageRank(
                personalization: readership,
                maxIterations: 300,
                tolerance: 1e-12
            )
            let expected = try articles.centrality(using: profile)
            var iterations: [Int] = []
            var last: [AdjacencyList.VertexDescriptor: Double] = [:]
            let observed =
                profile
                .observing(PageRankCentralityAlgorithm<AdjacencyList>.EventCases.iterationStarted) { iterations.append($0) }
                .observing(PageRankCentralityAlgorithm<AdjacencyList>.EventCases.converged) { last = $0.values }
            let status = try articles.centrality(storingIn: &scores, using: observed)
            #expect(scores.writes == 3 && scores.values == expected.values && scores.values == last)
            #expect(status.converged && iterations == Array(0 ..< status.iterations))
            #expect(abs(scores[hardware] / scores[billing] - 4) < 1e-10)
            #expect(abs(scores[index] - 0.85 / 1.85) < 1e-10)
            let total = scores.values.values.reduce(0, +)
            #expect(abs(total - 1) < 1e-10)
        }

        @Test func validatesBeforeWritingAndNormalizesLargeWeights() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            var scores = Scores<AdjacencyList.VertexDescriptor>()
            scores.values = [a: 42]
            for bad in [0.0, -1.0, Double.nan, Double.infinity] {
                let input = DictionaryPropertyMap([a: bad], defaultValue: 0)
                #expect(throws: PageRankError.invalidPersonalization) {
                    try graph.centrality(storingIn: &scores, using: .pageRank(personalization: input))
                }
            }
            #expect(scores.writes == 0 && scores.values == [a: 42])
            let weights = DictionaryPropertyMap([a: Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude / 2], defaultValue: 0)
            let status = try graph.centrality(storingIn: &scores, using: .pageRank(personalization: weights, maxIterations: 0))
            #expect(status.iterations == 0 && !status.converged)
            #expect(scores[a] == 2.0 / 3 && scores[b] == 1.0 / 3)

            let empty = AdjacencyList()
            let emptyStatus = try empty.centrality(storingIn: &scores, using: .pageRank(personalization: weights))
            #expect(emptyStatus.iterations == 0 && emptyStatus.converged && scores.writes == 2)
        }
    }
#endif
