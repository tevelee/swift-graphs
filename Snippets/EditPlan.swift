import Graphs

// Each task takes some days. An arrow leads from a task to one that waits for it.
var plan = AcyclicGraph<String, Int, Void>()
plan["Furnish"] = 1
plan["Paint"] = 2
plan["Sand"] = 1
try plan.addEdge(from: "Paint", to: "Furnish")
try plan.addEdge(from: "Sand", to: "Paint")

print(plan.canAddEdge(from: "Furnish", to: "Sand"))  // false
do {
    try plan.addEdge(from: "Furnish", to: "Sand")
} catch {
    print(error)  // The graph would have a cycle: Furnish → Sand → Paint → Furnish
}

// The order is always up to date.
var finish: [String: Int] = [:]
for task in plan.topologicalOrder {
    let start = plan.predecessors(of: task).map { finish[$0]! }.max() ?? 0
    finish[task] = start + plan[task]!
}
print(finish["Furnish"]!)  // 4
// snippet.hide
precondition(Array(plan.topologicalOrder) == ["Sand", "Paint", "Furnish"] && plan.edgeCount == 2)
precondition(finish == ["Sand": 1, "Paint": 3, "Furnish": 4])
