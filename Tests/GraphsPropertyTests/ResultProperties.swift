import Graphs
import PropertyBased
import Testing

/// Generate related values so equality is exercised even when random graphs are all distinct.
@Suite(.replaySeed)
struct ResultProperties {
    @Test func equalResultsObeyHashableLaws() async {
        await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
            let groups = spec.weakComponents.map { $0.sorted() }.sorted { $0.lexicographicallyPrecedes($1) }
            let reordered = groups.map { Array($0.reversed()) }
            let variants = [groups, reordered, Array(groups.reversed())]
            checkLaws(variants.map(ConnectedComponentsResult.init(components:)))
            checkLaws(variants.map(StronglyConnectedComponentsResult.init(components:)))
            checkLaws(variants.map(CliqueDetectionResult.init(cliques:)))
            checkLaws(variants.map { TopologicalSortResult(sortedVertices: $0.flatMap { $0 }) })

            // Nearby scores exercise comparisons that a uniform distribution is unlikely to reach.
            let score = Double(spec.arcs.count) / Double(spec.vertexCount + spec.arcs.count)
            let scores = [score, score.nextUp, score + 0.75e-9, score + 1.5e-9]
            let communities = scores.map { CommunityDetectionResult(communities: groups, modularity: $0) }
            checkLaws(communities + [CommunityDetectionResult(communities: reordered, modularity: score)])
        }
    }

    private func checkLaws<Value: Hashable>(_ values: [Value]) {
        for a in values {
            // swiftlint:disable:next identical_operands
            #expect(a == a)
            for b in values {
                #expect((a == b) == (b == a))
                if a == b {
                    #expect(a.hashValue == b.hashValue)
                    for c in values where b == c {
                        #expect(a == c)
                    }
                }
            }
        }
    }
}
