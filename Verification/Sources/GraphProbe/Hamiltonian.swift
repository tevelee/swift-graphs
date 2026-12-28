import Graphs
import VerificationModel

extension WalkQueries {
    func hamiltonian() -> HamiltonianReport {
        func walks<A: HamiltonianPathAlgorithm<G> & HamiltonianCycleAlgorithm<G>>(_ name: String, using algorithm: A) -> HamiltonianReport.Walks {
            var walks = HamiltonianReport.Walks()
            walks.path = query("\(name) path") { $0.hamiltonian.path(using: algorithm) }.map(route)
            walks.cycle = query("\(name) cycle") { $0.hamiltonian.cycle(using: algorithm) }.map(route)
            if let start = input.order.first, let end = input.order.last {
                walks.from = query("\(name) from") { $0.hamiltonian.path(from: start, using: algorithm) }.map(route)
                walks.between = query("\(name) between") { $0.hamiltonian.path(from: start, to: end, using: algorithm) }.map(route)
            }
            return walks
        }
        return HamiltonianReport(
            dirac: query("Dirac") { $0.hamiltonian.satisfiesDirac() },
            ore: query("Ore") { $0.hamiltonian.satisfiesOre() },
            hasPath: query("path") { $0.hamiltonian.hasPath() },
            hasCycle: query("cycle") { $0.hamiltonian.hasCycle() },
            heuristicPath: query("heuristic path decision") {
                $0.hamiltonian.hasPath(using: .heuristic())
            },
            heuristicCycle: query("heuristic cycle decision") {
                $0.hamiltonian.hasCycle(using: .heuristic())
            },
            backtracking: walks("backtracking", using: BacktrackingHamiltonianPath<G>()),
            heuristic: walks("heuristic", using: HeuristicHamiltonianPath<G>()),
            ordered: walks("ordered", using: BacktrackingHamiltonianPath<G>().orderingCandidates(by: >)),
            rereads: rereads
        )
    }
}
