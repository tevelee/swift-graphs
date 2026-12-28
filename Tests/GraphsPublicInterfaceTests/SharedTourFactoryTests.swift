import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    struct SharedTourFactoryTests {
        private func eulerian<A: EulerianPathAlgorithm<AdjacencyList> & EulerianCycleAlgorithm>(_ strategy: A) {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.eulerian.path(using: strategy)?.vertices == [a, b])
            #expect(graph.eulerian.cycle(using: strategy) == nil)
            graph.addEdge(from: b, to: a)
            #expect(graph.eulerian.cycle(using: strategy)?.edges.count == 2)
        }

        private func hamiltonian<A: HamiltonianPathAlgorithm<AdjacencyList> & HamiltonianCycleAlgorithm>(_ strategy: A) {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            #expect(graph.hamiltonian.path(using: strategy)?.vertices == [a, b, c])
            #expect(graph.hamiltonian.cycle(using: strategy) == nil)
            graph.addEdge(from: c, to: a)
            #expect(graph.hamiltonian.cycle(using: strategy)?.edges.count == 3)
        }

        @Test func pathsAndCycles() {
            eulerian(.hierholzer())
            hamiltonian(.backtracking())
            hamiltonian(.heuristic())
            hamiltonian(.heuristic(.nearestNeighbor))
            hamiltonian(.heuristic(.random))
            hamiltonian(.backtracking().orderingCandidates(by: .degreeBased))
            hamiltonian(.backtracking().orderingCandidates { _, _ in false })
            hamiltonian(.backtracking().orderingCandidates { _, _, _ in false })
        }
    }
#endif
