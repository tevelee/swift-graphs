import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    struct SharedTourFactoryTests {
        private func eulerian<A: EulerianPathAlgorithm<AdjacencyList> & EulerianCycleAlgorithm>(_ strategy: A) {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.eulerianPath(using: strategy)?.vertices == [a, b])
            #expect(graph.eulerianCycle(using: strategy) == nil)
            graph.addEdge(from: b, to: a)
            #expect(graph.eulerianCycle(using: strategy)?.edges.count == 2)
        }

        private func hamiltonian<A: HamiltonianPathAlgorithm<AdjacencyList> & HamiltonianCycleAlgorithm>(_ strategy: A) {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            #expect(graph.hamiltonianPath(using: strategy)?.vertices == [a, b, c])
            #expect(graph.hamiltonianCycle(using: strategy) == nil)
            graph.addEdge(from: c, to: a)
            #expect(graph.hamiltonianCycle(using: strategy)?.edges.count == 3)
        }

        @Test func pathsAndCycles() {
            eulerian(Hierholzer<AdjacencyList>())
            hamiltonian(BacktrackingHamiltonian<AdjacencyList>())
            hamiltonian(HeuristicHamiltonian<AdjacencyList>())
            hamiltonian(HeuristicHamiltonian<AdjacencyList>(heuristic: .nearestNeighbor))
            hamiltonian(HeuristicHamiltonian<AdjacencyList>(heuristic: .random))
            hamiltonian(BacktrackingHamiltonian<AdjacencyList>().orderingCandidates(by: .degreeBased))
            hamiltonian(BacktrackingHamiltonian<AdjacencyList>().orderingCandidates { _, _ in false })
            hamiltonian(BacktrackingHamiltonian<AdjacencyList>().orderingCandidates { _, _, _ in false })
        }
    }
#endif
