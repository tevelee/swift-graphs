import Graphs
import Testing

struct ResultRowTests {
    @Test func parallelPipesKeepBothAmounts() {
        var pipes = KeyedGraph<String, NoValue, NoValue>()
        let a = pipes.addEdge(from: "Tank", to: "Town")
        let b = pipes.addEdge(from: "Tank", to: "Town")
        let sent = [a: 3, b: 1]
        let flow = MaximumFlowResult(
            flowValue: 4,
            edgeFlows: sent,
            residualCapacities: [a: 0, b: 0],
            cutEdges: [a, b],
            sourceSideVertices: ["Tank"],
            sinkSideVertices: ["Town"]
        )
        let cheapest = MinimumCostFlowResult<String, KeyedEdge<String>, Int>(flowValue: 4, totalCost: 9, edgeFlows: sent, isFeasible: true)
        #expect(flow.description == "flow: 4\nTank → Town (1)\nTank → Town (3)")
        #expect(cheapest.description == "flow: 4, cost: 9\nTank → Town (1)\nTank → Town (3)")
    }

    private final class Counter {
        var labels = 0
    }

    private struct Pipe: Hashable, CustomStringConvertible {
        let id: Int
        let counter: Counter
        var description: String {
            counter.labels += 1
            return "pipe \(id)"
        }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    }

    @Test func idlePipesNeedNoLabel() {
        let counter = Counter()
        let sent = Dictionary(uniqueKeysWithValues: (0 ..< 64).map { (Pipe(id: $0, counter: counter), $0 == 1 ? 4 : 0) })
        let flow = MinimumCostFlowResult<Int, Pipe, Int>(flowValue: 4, totalCost: 9, edgeFlows: sent, isFeasible: true)
        #expect(flow.description == "flow: 4, cost: 9\npipe 1 (4)")
        #expect(counter.labels == 1)
    }

    private struct Stop: Hashable, CustomStringConvertible {
        let platform: Int
        var description: String { "Depot" }
    }

    @Test func equalStationLabelsBreakTiesOnBothAxes() {
        let a = Stop(platform: 1)
        let b = Stop(platform: 2)
        let c = Stop(platform: 3)
        let rows: [Stop: [Stop: Cost<Int>]] = [
            a: [a: .finite(0), b: .finite(5), c: .finite(3)],
            b: [a: .finite(4), b: .finite(0), c: .finite(1)],
            c: [a: .infinite, b: .infinite, c: .finite(0)],
        ]
        let result = AllPairsShortestPaths<Stop, String, Int>(distances: rows, predecessors: [:])
        #expect(result.description == "Depot\nDepot → Depot (1), Depot (4)\nDepot → Depot (3), Depot (5)")
        #expect(result.eccentricities().description == "Depot (4)\nDepot (5)\nDepot (∞)\nradius: 4, diameter: ∞")
    }
}
