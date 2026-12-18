import Foundation
import Testing
import VerificationEngine
import VerificationModel

@testable import GraphVerification

@Suite struct GraphRecipeTests {
    private func generator(_ json: String, for id: String) throws -> (inout Generator) throws -> Input {
        let operation = try #require(GraphOperation.named(id))
        return try JSONDecoder().decode(GraphRecipe.self, from: Data(json.utf8)).generator(for: operation)
    }

    @Test func emptyRecipeKeepsHistoricalSeedStream() throws {
        let generate = try generator("{}", for: "path/astarConsistent")
        // The operation seed for path/astarConsistent on the original verifier's --seed 72601.
        var random = Generator(state: 0xcf76_b4d6_4423_1dd7)
        let first = try generate(&random)
        #expect(first.order == [4, 5, 1, 2, 0, 3, 6])
        #expect(first.source == 4 && first.target == 1 && first.parameter == 2)
        #expect(first.edges.isEmpty)
        #expect(first.heuristic == [1, 0, 1, 1, 1, 1, 1])
        let second = try generate(&random)
        #expect(second.order == [0, 1, 2])
        #expect(second.edges.map(\.weight) == [5, 9, 5])
        #expect(second.heuristic == [0, 2, 2])
    }

    @Test(arguments: ["path/astarConsistent", "path/astarAdmissible", "path/astarUntilAny"])
    func zeroWeightCyclesPreserveShapeAndValidHeuristics(id: String) throws {
        let operation = try #require(GraphOperation.named(id))
        let generate = try generator(#"{"topology":"cycle","vertices":[1,8],"weights":0}"#, for: id)
        var a = Generator(state: 44)
        var b = Generator(state: 44)
        var counts = Set<Int>()
        for _ in 0 ..< 64 {
            let input = try generate(&a)
            #expect(try input == generate(&b))
            counts.insert(input.count)
            try input.validate(for: operation)
            #expect(input.source == input.order.first && input.target == input.order.last)
            #expect(input.edges.map(\.source) == input.order)
            #expect(input.edges.map(\.target) == Array(input.order.dropFirst()) + [input.order[0]])
            #expect(input.edges.allSatisfy { $0.weight == 0 })
            #expect(input.heuristic == Array(repeating: 0, count: input.count))
            if operation.profile.query == .multiGoal { #expect(input.goals == [input.order.last!]) }
        }
        #expect(counts.contains(1) && counts.contains(8))
    }

    @Test func seededDAGsVaryListingOrderAndKeepParallelArcs() throws {
        let generate = try generator(#"{"topology":"dag","vertices":[0,8]}"#, for: "topology/priority")
        var first = Generator(state: 731)
        var replay = first
        var sizes: Set<Int> = []
        var parallel = false
        var lateRoot = false
        var shuffled = false
        for _ in 0 ..< 128 {
            let input = try generate(&first)
            #expect(try input == generate(&replay))
            #expect(input.isWellFormed && !input.graph.hasDirectedCycle)
            sizes.insert(input.count)
            let pairs = input.edges.map { [$0.source, $0.target] }
            parallel = parallel || Set(pairs).count < pairs.count
            lateRoot = lateRoot || input.edges.contains { input.order[$0.source] > input.order[$0.target] }
            shuffled = shuffled || input.edges.contains { $0.source > $0.target }
        }
        #expect(sizes == Set(0 ... 8))
        #expect(parallel && lateRoot && shuffled)
    }

    @Test func dagRecipeHonorsUniqueStorageAndFiniteSignedCosts() throws {
        let matrix = try generator(#"{"topology":"dag","vertices":8}"#, for: "distance/matrix")
        let signed = try generator(#"{"topology":"dag","vertices":8,"weights":-2}"#, for: "distance/johnson")
        var rng = Generator(state: 42)
        for _ in 0 ..< 32 {
            let input = try matrix(&rng)
            #expect(Set(input.edges.map { [$0.source, $0.target] }).count == input.edges.count)
            let dag = try signed(&rng)
            #expect(dag.edges.allSatisfy { $0.weight == -2 } && !dag.graph.hasDirectedCycle)
        }
    }

    @Test func disconnectedQueriesCrossComponents() throws {
        let generate = try generator(#"{"topology":"disconnected","vertices":5,"weights":2}"#, for: "path/dijkstra")
        var random = Generator(state: 64)
        let graph = try generate(&random)
        let (a, b, c, d, e) = (graph.order[0], graph.order[1], graph.order[2], graph.order[3], graph.order[4])
        #expect(graph.edges.map { [$0.source, $0.target] } == [[a, b], [c, d], [d, e]])
        #expect(graph.source == a && graph.target == e)
        #expect(graph.distances(from: a, arcs: graph.edges).cost[e] == nil)
    }

    @Test func authoredSignedWeightsAndCapacitiesStayWithinTheirRanges() throws {
        let generate = try generator(#"{"topology":"parallelEdges","vertices":8,"weights":[-5,-3],"capacities":[0,3]}"#, for: "flow/minCost")
        var random = Generator(state: 124)
        var weights = Set<Int>()
        var capacities = Set<Int>()
        for _ in 0 ..< 32 {
            let graph = try generate(&random)
            #expect(graph.count == 8 && graph.edges.count == 2 && graph.source != graph.target)
            #expect(graph.edges.allSatisfy { $0.source == graph.source && $0.target == graph.target })
            weights.formUnion(graph.edges.map(\.weight))
            capacities.formUnion(graph.edges.map(\.capacity))
        }
        #expect(weights == Set(-5 ... -3))
        #expect(capacities == Set(0 ... 3))
    }

    @Test func vertexBoundsAndWeightsAlsoApplyToInheritedLayouts() throws {
        var random = Generator(state: 712)
        let grid = try generator(#"{"vertices":8,"weights":3}"#, for: "path/gridAStar")
        let matrix = try generator(#"{"vertices":2,"weights":0}"#, for: "distance/matrix")
        let empty = try generator(#"{"vertices":0,"topology":"edgeless"}"#, for: "distance/multiSourceHops")
        var foundGridArc = false
        for _ in 0 ..< 32 {
            let graph = try grid(&random)
            #expect(graph.count == 8 && graph.grid != nil && graph.isWellFormed)
            #expect(graph.edges.allSatisfy { $0.weight == 3 })
            foundGridArc = foundGridArc || !graph.edges.isEmpty
            let unique = try matrix(&random)
            #expect(unique.count == 2 && unique.edges.allSatisfy { $0.weight == 0 })
            #expect(Set(unique.edges.map { [$0.source, $0.target] }).count == unique.edges.count)
        }
        #expect(foundGridArc)
        let edgeless = try empty(&random)
        #expect(edgeless.vertices.isEmpty && edgeless.edges.isEmpty && edgeless.sources?.isEmpty == true)
    }

    @Test func profilesWithFiniteDistancesAllowNegativeChains() throws {
        var random = Generator(state: 8)
        let generate = try generator(#"{"topology":"chain","vertices":3,"weights":-7}"#, for: "distance/spfa")
        let graph = try generate(&random)
        let distances = graph.distances(from: try #require(graph.source), arcs: graph.edges)
        #expect(!distances.negativeCycle)
        #expect(distances.cost[try #require(graph.target)] == -14)
    }

    @Test func namedQueryRangesReachBothBounds() throws {
        var random = Generator(state: 912)
        let generate = try generator(#"{"topology":"chain","vertices":8,"maxDepth":[0,3]}"#, for: "search/depthLimited")
        var depths = Set<Int>()
        for _ in 0 ..< 40 {
            let graph = try generate(&random)
            #expect(graph.edges.count == 7)
            depths.insert(graph.parameter)
        }
        #expect(depths == Set(0 ... 3))
    }

    @Test(arguments: [
        (#"{"k":32}"#, "paths/yen", 32),
        (#"{"maxDestinationRank":2}"#, "distance/bfsFiltered", 2),
        (#"{"maxEdgeWeight":4}"#, "search/dfsFiltered", 4),
        (#"{"parameter":[7,7]}"#, "traversal/multiSourceDepthLimited", 7),
    ])
    func namedOrRawQueryLimitsSetTheWireValue(json: String, id: String, expected: Int) throws {
        var random = Generator(state: 467)
        let generate = try generator(json, for: id)
        #expect(try generate(&random).parameter == expected)
    }

    @Test func signedWeightsAreAllowedForBreadthFirstSearch() throws {
        var random = Generator(state: 25)
        let generate = try generator(#"{"vertices":2,"topology":"cycle","weights":-8}"#, for: "search/bfs")
        let graph = try generate(&random)
        #expect(graph.edges.map(\.weight) == [-8, -8])
    }

    @Test(arguments: [
        (#"{"parameter":0,"maxDepth":0}"#, "search/depthLimited"), (#"{"maxDepth":[2,5]}"#, "path/dijkstra"),
        (#"{"k":[-1,2]}"#, "paths/yen"), (#"{"maxEdgeWeight":33}"#, "search/bfsFiltered"),
        (#"{"parameter":[0,5]}"#, "generation/erdosRenyi"), (#"{"parameter":5}"#, "generation/wattsStrogatz"),
        (#"{"vertises":2}"#, "path/dijkstra"), (#"{"vertices":[4,2]}"#, "path/dijkstra"),
        (#"{"vertices":[2,3,4]}"#, "path/dijkstra"), (#"{"vertices":0}"#, "path/dijkstra"),
        (#"{"vertices":9}"#, "search/bfs"), (#"{"topology":"cycle","vertices":0}"#, "properties/cyclic"),
        (#"{"topology":"parallelEdges","vertices":1}"#, "search/dfs"), (#"{"topology":"chain"}"#, "path/gridAStar"),
        (#"{"topology":"parallelEdges"}"#, "distance/matrix"), (#"{"topology":"chain"}"#, "matching/hopcroftKarp"),
        (#"{"topology":"cycle"}"#, "generation/wattsStrogatz"), (#"{"weights":3}"#, "generation/erdosRenyi"),
        (#"{"weights":0}"#, "path/gridDijkstra"), (#"{"weights":-1}"#, "path/dijkstra"),
        (#"{"topology":"cycle","weights":-1}"#, "distance/spfa"), (#"{"weights":[-1,4]}"#, "flow/minCost"),
        (#"{"capacities":-1}"#, "flow/dinic"), (#"{"capacities":1}"#, "path/dijkstra"),
        (#"{"weights":-9223372036854775808}"#, "distance/negativeCycleSPFA"), (#"{"capacities":9223372036854775807}"#, "flow/dinic"),
    ])
    func invalidRecipesFailBeforeGenerating(json: String, id: String) {
        #expect(throws: (any Error).self) { _ = try generator(json, for: id) }
    }
}
