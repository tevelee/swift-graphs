import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func oneDAGStrategySelectsEitherExtremeAndIgnoresIrrelevantCycles() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 5)
            (0, 1, 7)
            (1, 2, -9)
            (0, 2, 1)
            (0, 3, 0)
            (3, 3, 0)
        }
        let strategy = DAGPaths<WeightedGraph<Int, Int>, Int>(weight: .value)
        let shortest = graph.shortestPath(from: 0, to: 2, using: strategy)
        #expect(shortest?.edges.map { graph[$0] } == [5, -9])
        #expect(graph.longestPath(from: 0, to: 2, using: strategy)?.vertices == [0, 2])
        #expect(graph.pathCount(from: 0, to: 2) == 3)
        #expect(graph.shortestPath(from: 0, to: 3, using: .dag(weight: .value)) == nil)
        #expect(graph.longestPath(from: 0, to: 3, using: .dag(weight: .value)) == nil)
        #expect(graph.shortestPath(from: 2, to: 0, using: strategy) == nil)
        #expect(graph.shortestPath(from: 2, to: 2, using: strategy)?.vertices == [2])
    }

    @Test func longestPathExaminesOnlyEdgesOnRoutesToTheGoal() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, -3)
            (0, 1, 4)
            (1, 2, -1)
            (0, 3, 10)
            (3, 3, 20)
        }
        var weights: [Int] = []
        let strategy = DAGPaths<WeightedGraph<Int, Int>, Int>(weight: .value)
        let observed = strategy.observing(.edgeExamined) { weights.append(graph[$0]) }
        let path = graph.longestPath(from: 0, to: 2, using: observed)
        #expect(weights.sorted() == [-3, -1, 4])
        #expect(path?.edges.map { graph[$0] } == [4, -1])
        #expect(path?.edges == graph.longestPath(from: 0, to: 2, weight: .value)?.edges)
    }

    @Test(arguments: [false, true])
    func cancellingAnExaminedDAGEdgeSkipsItsCost(shortest: Bool) async {
        await Task {
            let input = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
            var events = 0
            var costs = 0
            func run<G: IncidenceGraph>(_ graph: G) -> [Int]? where G.VertexDescriptor == Int {
                let algorithm = DAGPaths<G, Int>(
                    weight: .edge { _ in
                        costs += 1
                        return 1
                    }
                ).observing(.edgeExamined) { _ in
                    events += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                if shortest { return graph.shortestPath(from: 0, to: 2, using: algorithm)?.vertices }
                return graph.longestPath(from: 0, to: 2, using: algorithm)?.vertices
            }

            let completed = try? input.withTaskCancellation { graph in
                #expect(run(graph) == nil)
                return true
            }
            #expect(completed == nil)
            #expect(events == 1 && costs == 0)

            // The same observer on an ordinary graph does not opt into cancellation.
            events = 0
            costs = 0
            #expect(run(input) == (shortest ? [0, 2] : [0, 1, 2]))
            #expect(events == 3 && costs == 3)
        }.value
    }

    @Test func dagOrdersOutOfRangePrefixesWithoutWrapping() {
        let graph = WeightedGraph<Int, Int8> {
            (0, 1, 125)
            (1, 2, 10)
            (0, 2, 120)
            (2, 3, -100)
        }
        #expect(graph.shortestPath(from: 0, to: 3, using: .dag(weight: .value))?.vertices == [0, 2, 3])
        #expect(graph.longestPath(from: 0, to: 3, using: .dag(weight: .value))?.vertices == [0, 1, 2, 3])
    }
#endif
