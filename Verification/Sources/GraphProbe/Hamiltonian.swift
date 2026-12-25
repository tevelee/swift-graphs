import Graphs
import VerificationModel

extension WalkQueries {
    func hamiltonian() -> HamiltonianReport {
        func walks<A: HamiltonianPathAlgorithm<G> & HamiltonianCycleAlgorithm<G>>(_ name: String, using algorithm: A) -> HamiltonianReport.Walks {
            var walks = HamiltonianReport.Walks()
            walks.path = query("\(name) path") { $0.hamiltonianPath(using: algorithm) }.map(route)
            walks.cycle = query("\(name) cycle") { $0.hamiltonianCycle(using: algorithm) }.map(route)
            if let start = input.order.first, let end = input.order.last {
                walks.from = query("\(name) from") { $0.hamiltonianPath(from: start, using: algorithm) }.map(route)
                walks.between = query("\(name) between") { $0.hamiltonianPath(from: start, to: end, using: algorithm) }.map(route)
            }
            return walks
        }
        return HamiltonianReport(
            dirac: query("Dirac") { $0.satisfiesDirac() },
            ore: query("Ore") { $0.satisfiesOre() },
            hasPath: query("path") { $0.hasHamiltonianPath() },
            hasCycle: query("cycle") { $0.hasHamiltonianCycle() },
            heuristicPath: query("heuristic path decision") {
                $0.hasHamiltonianPath(using: .standard(), oreAlgorithm: .standard(), pathAlgorithm: .heuristic())
            },
            heuristicCycle: query("heuristic cycle decision") {
                $0.hasHamiltonianCycle(using: .standard(), oreAlgorithm: .standard(), cycleAlgorithm: .heuristic())
            },
            backtracking: walks("backtracking", using: BacktrackingHamiltonianPath<G>()),
            heuristic: walks("heuristic", using: HeuristicHamiltonianPath<G>()),
            ordered: walks("ordered", using: BacktrackingHamiltonianPath<G>().orderingCandidates(by: >)),
            rereads: rereads
        )
    }
}
