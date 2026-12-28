import Graphs
import Testing

struct PropertyStrategyDispatchTests {
    // A client knows every stop, even though its graph only generates outgoing routes.
    private struct DeclaredSides<G: IncidenceGraph>: BipartitionAlgorithm where G.VertexDescriptor == Int {
        typealias Graph = G
        typealias Event = Int
        let stops: [Int]

        func color(in graph: G, observation: AlgorithmObservation<Int>?, assign: (Int, BipartitePartition) -> Void) -> Bool {
            for stop in stops {
                observation?.receive(stop)
                guard graph.successors(of: stop).allSatisfy({ $0.isMultiple(of: 2) != stop.isMultiple(of: 2) }) else { return false }
                assign(stop, stop.isMultiple(of: 2) ? .left : .right)
            }
            return true
        }
    }

    @Test func aClientCanSupplyTheVertexDomain() {
        let routes = LazyIncidenceGraph { (stop: Int) in stop == 0 ? [1] : [] }
        var seen: [Int] = []
        func declared<G: IncidenceGraph>(for graph: G) -> DeclaredSides<G> where G.VertexDescriptor == Int { .init(stops: [0, 1, 3]) }
        let sides = declared(for: routes).observing { seen.append($0) }
        let partition = routes.bipartition(using: sides)
        #expect(partition?.left == [0])
        #expect(partition?.right == [1, 3])
        #expect(seen == [0, 1, 3])
        #expect(routes.isBipartite(using: sides))
        #expect(seen == [0, 1, 3, 0, 1, 3])
    }

    @Test func strategyRequirementsSufficeForGenericDispatch() {
        func connected<A: ConnectedPropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
            graph.isConnected(using: strategy)
        }
        func cyclic<A: CyclicPropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
            graph.isCyclic(using: strategy)
        }
        func tree<A: TreePropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
            graph.isTree(using: strategy)
        }
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        graph.addEdge(from: a, to: b)
        #expect(connected(graph, using: .bfs()))
        #expect(!cyclic(graph, using: .dfs()))
        #expect(tree(graph, using: .dfs()))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func hamiltonianRequirementsSufficeForGenericDispatch() {
            func dirac<A: DiracPropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
                graph.hamiltonian.satisfiesDirac(using: strategy)
            }
            func ore<A: OrePropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
                graph.hamiltonian.satisfiesOre(using: strategy)
            }
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(dirac(graph, using: .standard()) == graph.hamiltonian.satisfiesDirac())
            #expect(ore(graph, using: .standard()) == graph.hamiltonian.satisfiesOre())
        }
    #endif
}
