import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct EventCaseCompletionTests {
    private func selectors(_ source: String) throws -> [String] {
        try completions(in: source).filter { $0.module == "Graphs" }.map(\.name).sorted()
    }

    @Test func selectorListRequiresAnEventWithCases() throws {
        let custom = try selectors("func test<A: AlgorithmObserving>(_ a: A) { _ = a.observing(.1️⃣) { _ in } }")
        #expect(!custom.contains("cases()"))
        let bfs = try selectors(
            """
            func visit(_ graph: WeightedGraph<Int, UInt>) {
                _ = graph.traverse(from: 0, using: .bfs().observing(.1️⃣) { _ in })
            }
            """
        )
        #expect(bfs.filter { $0.lowercased().hasPrefix("cases") } == ["cases()"])
    }

    @Test func breadthFirstSearch() throws {
        let names = try selectors(
            """
            func visit(_ graph: WeightedGraph<Int, UInt>) {
                _ = graph.traverse(from: 0, using: .bfs().observing(.cases().1️⃣) { _ in })
            }
            """
        )
        #expect(names.contains("treeEdgeTraversed"))
        #expect(names.contains("vertexDiscovered"))
        #expect(!names.contains("edgeRelaxed"))
    }

    #if FULL_COMPLETIONS
        @Test func randomGraphModels() throws {
            func menu(_ model: String) throws -> [String] {
                try selectors(
                    """
                    func run() {
                        _ = AdjacencyList.randomGraph(vertexCount: 6, using: \(model).observing(.cases().1️⃣) { _ in })
                    }
                    """
                )
            }

            let pairs = ["edgeAdded", "edgeSkipped", "vertexAdded", "vertexPairExamined"]
            #expect(try menu(".erdosRenyi(edgeProbability: 0.5)") == pairs)
            #expect(try menu(".independentEdges { _, _ in 1 }.withGenerator(SystemRandomNumberGenerator())") == pairs)
            let ring = try menu(".wattsStrogatz(averageDegree: 2, rewiringProbability: 0.5)")
            #expect(ring == ["edgeRewired", "rewiringSkipped", "ringEdgeCreated", "vertexAdded"])
            let growth = try menu(".barabasiAlbert(edgesPerVertex: 2)")
            #expect(growth == ["degreeUpdated", "edgeAdded", "targetSelected", "vertexAdded"])
        }

        @Test func matching() throws {
            func menu(_ strategy: String) throws -> [String] {
                try selectors(
                    """
                    func match(_ offers: WeightedGraph<Int, UInt>) {
                        guard let jobs = offers.bipartiteView() else { return }
                        _ = jobs.maximumMatching(using: \(strategy).observing(.cases().1️⃣) { _ in })
                    }
                    """
                )
            }

            #expect(try menu(".blossom()") == ["blossomContracted", "matchingAugmented", "vertexExamined"])
            let hungarian = try menu(".hungarian(minimizing: .value)")
            #expect(hungarian == ["alternatingPathFound", "edgeExamined", "vertexExamined"])
            #expect(try menu(".hungarian(maximizing: .value)") == hungarian)
            let hopcroftKarp = try menu(".hopcroftKarp()")
            #expect(
                hopcroftKarp == [
                    "augmentingPathFound", "edgeExamined", "iterationStarted", "matchingAugmentationStarted", "matchingUpdated", "vertexExamined",
                ]
            )
            #expect(try menu(".hopcroftKarp().observing { _ in }") == hopcroftKarp)
        }

        @Test func maximumFlow() throws {
            func menu(_ strategy: String) throws -> [String] {
                try selectors(
                    """
                    func solve(_ network: WeightedGraph<Int, Int>) {
                        _ = network.flow(from: 0, to: 1).maximum(
                            using: \(strategy).observing(.cases().1️⃣) { _ in }
                        )
                    }
                    """
                )
            }

            #expect(
                try menu(".dinic()") == [
                    "blockingFlowSearchStarted", "edgeBlocked", "edgeExamined", "flowUpdated", "levelAssigned",
                    "levelGraphBuildStarted", "pathAugmentationStarted",
                ]
            )
            #expect(
                try menu(".edmondsKarp(capacity: .value)") == [
                    "edgeExamined", "flowUpdated", "levelAssigned", "pathAugmentationStarted", "pathSearchStarted",
                ]
            )
            let fordFulkerson = try menu(".fordFulkerson()")
            #expect(fordFulkerson == ["edgeExamined", "flowUpdated", "pathAugmentationStarted", "pathSearchStarted"])
            #expect(try menu(".fordFulkerson().augmentingPaths(using: .dfs())") == fordFulkerson)
        }

        @Test func minimumCostFlow() throws {
            let names = try selectors(
                """
                func ship(_ network: WeightedGraph<Int, Int>) {
                    _ = network.flow(from: 0, to: 1).minimumCost(
                        demand: 2,
                        using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .value)
                            .observing(.cases().flowUpdated) { _ in }
                            .observing(.cases().1️⃣) { _ in }
                    )
                }
                """
            )
            #expect(names == ["flowUpdated", "iterationCompleted", "pathAugmentationStarted", "pathSearchStarted"])
        }
    #endif
}
