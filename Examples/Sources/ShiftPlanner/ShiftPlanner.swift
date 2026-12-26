import Graphs

@main
struct ShiftPlanner {
    static func main() {
        for line in schedule(absent: Set(CommandLine.arguments.dropFirst())) { print(line) }
    }

    static func schedule(absent: Set<String>) -> [String] {
        let shifts = ["Morning", "Evening"]
        let offers = [
            (worker: "Ada", shift: "Morning", cost: 1),
            (worker: "Ada", shift: "Evening", cost: 2),
            (worker: "Ben", shift: "Morning", cost: 1),
            (worker: "Ben", shift: "Evening", cost: 8),
        ]

        var roster = KeyedGraph<String, NoValue, Int>()
        for shift in shifts { roster.addVertex(shift) }
        for offer in offers where !absent.contains(offer.worker) {
            roster.addVertex(offer.worker)
            roster.addEdge(from: offer.worker, to: offer.shift, value: offer.cost)
        }

        guard let choices = roster.bipartiteView() else { return ["Check that each offer links a person to a shift."] }
        let costs = choices.costFromBase(.value(\.self))
        let plan = choices.maximumMatching(using: .hungarian(minimizing: costs))
        let assignments = shifts.map { shift in
            "\(shift) — \(plan.partner(of: shift) ?? "unfilled")"
        }
        let total = plan.matchingEdges.reduce(0) { $0 + roster[$1] }
        return assignments + ["Total cost \(total)"]
    }
}
