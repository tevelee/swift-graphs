import Graphs
import Testing

struct CostTests {
    @Test func aFiniteCostGivesItsWeight() {
        #expect(Cost.finite(3).finiteValue == 3)
        #expect(Cost<Int>.infinite.finiteValue == nil)
        let minutes: [Cost<UInt>] = [2, .infinite, 5]
        #expect(minutes.compactMap(\.finiteValue) == [2, 5])
    }

    @Test func missingEntriesDifferFromInfiniteCosts() {
        let row: [Int: Cost<Int>] = [0: 0, 1: .infinite]
        #expect(row[0] == .finite(0))
        #expect(row[1] == .infinite)
        #expect(row[1] != nil)
        #expect(row[2] == nil)
    }

    @Test func groupDestinationsBySavedCost() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (3, 3)])
        let saved = graph.shortestPaths(from: 0)
        let groups = Dictionary(grouping: 0 ... 4) { saved.distance(to: $0) }
        #expect(groups[.finite(0)] == [0])
        #expect(groups[.finite(1)] == [1, 2])
        #expect(groups[.infinite] == [3])
        #expect(groups[nil] == [4])
    }

    @Test func literalsMakeCostsOfEveryNumberType() {
        let hops: Cost<Int> = 3
        let small: Cost<UInt8> = 3
        let meters: Cost<Double> = 3
        let ratio: Cost<Float> = 1.5
        #expect(hops == .finite(3) && small == .finite(3))
        #expect(meters == .finite(3.0) && ratio == .finite(1.5))
        #expect(hops + 1 == 4 && meters + 0.5 == 3.5 && Cost<Int>.infinite + 1 == .infinite)
    }

    @Test func aLiteralExtendsAnUnsignedCost() {
        let hops: Cost<UInt> = 3
        #expect(hops + 2 == 5 && Cost<UInt>.infinite + 2 == .infinite)
    }

    @Test func totalsOfWeightsStillInferTheirType() {
        let whole = [1 as UInt, 2].reduce(0, +)
        let half = [0.5, 1].reduce(0, +) / 2
        #expect(whole == 3 && half == 0.75)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func hopCountsCompareWithLiterals() {
            let trails = InlineGraph(edges: [("a", "b"), ("b", "c")]).indexingIncomingEdges().undirected()
            #expect(trails.distanceMetrics.diameter(using: .bfs()) == 2)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func distancesCompareWithLiterals() {
            let roads = WeightedGraph<String, UInt>(edges: [("a", "b", 2), ("b", "c", 3)])
            let distances = roads.shortestPaths(from: "a", using: .dijkstra(weight: .value))
            #expect(distances.distance(to: "c") == 5)
            #expect(distances.distance(to: "c")?.finiteValue == 5)
        }
    #endif
}
