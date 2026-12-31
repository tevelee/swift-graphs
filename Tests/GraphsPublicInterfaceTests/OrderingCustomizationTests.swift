import Graphs
import Testing

struct OrderingCustomizationTests {

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        private struct RepeatedOrder: VertexOrderingAlgorithm {
            func vertexOrder(in graph: KeyedGraph<Int, Int, Int>, observation: AlgorithmObservation<Int>?) -> [Int] {
                [2, 0, 2, 1]
            }
        }

        @Test func aCustomOrderKeepsThePositionsItReturned() {
            let graph = KeyedGraph<Int, Int, Int>(vertices: 0 ..< 3) { $0 }
            let order = graph.vertexOrder(using: RepeatedOrder())
            #expect(order.orderedVertices == [2, 0, 2, 1])
            #expect(order.position(of: 2) == 0)
            #expect(order.vertex(at: 2) == 2)
            #expect(order.position(of: 1) == 3)
        }

        @Test func sortAndBreakSaturationTies() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            let order = graph.vertexOrder(using: .sorted { $0 == b && $1 != b })
            #expect(order.orderedVertices == [b, a])
            let colors = graph.coloring(using: .dsatur().breakingTies { $0 == b && $1 != b })
            #expect(colors.vertexColors[b] == 0 && colors.isProper)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func aTieBreakerCannotOverrideALighterParallelLink() {
            let links = WeightedGraph<Int, Int> {
                (0, 1, 0)
                (0, 1, -1)
            }.undirected()
            typealias Edge = UndirectedGraphView<WeightedGraph<Int, Int>>.EdgeDescriptor
            func prefer(_ a: Edge, _ b: Edge) -> Bool {
                #expect(links[a] == links[b])
                return links[a] > links[b]
            }
            let forests = [
                links.minimumSpanningForest(using: .kruskal(weight: .value).breakingTies(by: prefer)),
                links.minimumSpanningForest(using: .prim(weight: .value).breakingTies(by: prefer)),
                links.minimumSpanningForest(using: .boruvka(weight: .value).breakingTies(by: prefer)),
            ]
            for forest in forests {
                #expect(forest.edges().map { links[$0] } == [-1])
                #expect(forest.totalWeight == -1)
            }
        }

        @Test func spanningEdgePriorities() throws {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
            let cost = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, Int>.uniform(4)
            func prefer(_ a: SimpleEdge<Int>, _ b: SimpleEdge<Int>) -> Bool {
                (a.destination, a.source) > (b.destination, b.source)
            }
            let forest = graph.minimumSpanningForest(using: .kruskal(weight: cost).breakingTies(by: prefer))
            let merged = graph.minimumSpanningForest(using: .boruvka(weight: cost).breakingTies(by: prefer))
            #expect(forest.edges().map(\.destination) == [2, 2])
            #expect(merged.edges().map(\.destination) == [2, 2])
            let stream = graph.spanningTreeEdges(using: .prim(weight: cost).breakingTies(by: prefer).startingAt(0))
            // After 0 → 2, the edge 1 → 2 comes before 0 → 1 because it has the later destination.
            #expect(stream.map(\.destination) == [2, 2])
            let tree = try #require(graph.minimumSpanningTree(using: .prim(weight: cost).startingAt(0).breakingTies(by: prefer)))
            #expect(tree.edges() == Array(stream) && tree.totalWeight == 8)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
        @Test func contextualOrder() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 1)])
            let path = graph.hamiltonian.path(
                from: 0,
                using: .backtracking().orderingCandidates { from, a, b in
                    abs(a - from) > abs(b - from)
                }
            )
            #expect(path?.vertices == [0, 2, 1])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
        @Test func reciprocalMembership() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 1)])
            let groups = graph.maximalCliques(using: .bronKerbosch().requiringReciprocalEdges().minimumSize(2))
            #expect(groups.map { Set($0) } == [[1, 2]])
            let excluded = graph.cliques(using: .bronKerbosch().containing(0).requiringReciprocalEdges().minimumSize(2))
            #expect(excluded.cliques.isEmpty)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
        @Test func pairProbabilities() {
            var calls = 0
            let sample = AdjacencyList.randomGraph(
                vertexCount: 4,
                using: .independentEdges { _, _ in
                    calls += 1
                    return calls.isMultiple(of: 2) ? 1 : 0
                }
            )
            #expect(calls == 6 && sample.edgeCount == 3)
        }
    #endif

}
