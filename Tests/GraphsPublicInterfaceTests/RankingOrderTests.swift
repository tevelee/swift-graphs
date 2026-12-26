#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    /// Swift seeds hashing differently in every process, so an order taken from a dictionary changes between runs.
    /// Sixteen tied vertices make an accidental match with graph order practically impossible.
    struct RankingOrderTests {
        private static let names = (0 ..< 16).map { "v\(15 - $0)" }
        private let ring = WeightedGraph<String, UInt>(edges: names.indices.map { (names[$0], names[($0 + 1) % names.count], 1) })

        private func expectGraphOrder(_ result: CentralityResult<String>, sourceLocation: SourceLocation = #_sourceLocation) {
            #expect(result.isComplete, sourceLocation: sourceLocation)
            #expect(Set(result.values.values).count == 1, "Every vertex should have the same score", sourceLocation: sourceLocation)
            #expect(result.verticesByCentrality() == Self.names, sourceLocation: sourceLocation)
            #expect(result.mostCentralVertex() == Self.names.first, sourceLocation: sourceLocation)
        }

        @Test func tiedVerticesKeepGraphOrder() throws {
            expectGraphOrder(ring.centrality())
            expectGraphOrder(ring.centrality(using: .degree()))
            expectGraphOrder(ring.centrality(using: .degree().unnormalized()))
            expectGraphOrder(ring.centrality(using: .closeness()))
            expectGraphOrder(ring.centrality(using: .closeness(using: .bfs())))
            expectGraphOrder(ring.centrality(using: .betweenness()))
            expectGraphOrder(ring.centrality(using: .eigenvector()))
            expectGraphOrder(ring.centrality(using: .eigenvector().observing { _ in }))
            expectGraphOrder(ring.centrality(using: .eigenvector(maxIterations: 0)))
            expectGraphOrder(ring.centrality(using: .pageRank()))
            let weights = DictionaryPropertyMap<String, Double>(defaultValue: 1)
            expectGraphOrder(try ring.centrality(using: .pageRank().personalized(by: weights)))
        }

        // Around a ring, each vertex adds the same fractions in another order and rounds differently.
        @Test func isolatedVerticesKeepGraphOrder() {
            let islands = WeightedGraph<String, UInt>(vertices: Self.names, edges: [])
            expectGraphOrder(islands.centrality(using: .harmonic()))
        }

        @Test func higherScoresStillComeFirst() {
            let star = WeightedGraph<String, UInt>(vertices: ["b", "a", "hub"], edges: [("hub", "a", 1), ("hub", "b", 1), ("a", "b", 1)])
            let ranking = star.centrality(using: .degree())
            #expect(ranking.verticesByCentrality() == ["hub", "a", "b"])
            #expect(ranking.mostCentralVertex() == "hub")
        }

        @Test func aCustomResultRanksTiesInTheGivenOrder() {
            let scores = Dictionary(uniqueKeysWithValues: Self.names.map { ($0, 1.0) })
            expectGraphOrder(CentralityResult(values: scores, vertices: Self.names))
        }

        @Test func verticesWithOneColorKeepGraphOrder() {
            let islands = WeightedGraph<String, UInt>(vertices: Self.names, edges: [])
            #expect(islands.coloring().vertices(with: 0) == Self.names)
            #expect(islands.coloring(using: .welshPowell()).vertices(with: 0) == Self.names)
            #expect(islands.coloring(using: .dsatur()).vertices(with: 0) == Self.names)
        }
    }
#endif
