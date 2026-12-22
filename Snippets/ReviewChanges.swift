import Graphs

let old = WeightedGraph<String, Int>(edges: [("App", "Core", 3), ("App", "Legacy", 1), ("Feed", "Core", 2)])
let new = WeightedGraph<String, Int>(edges: [("App", "Core", 5), ("Feed", "Core", 2), ("App", "Settings", 1)])

let changes = new.difference(from: old)
print(changes)
// - Legacy
// + Settings
// - App → Legacy: 1
// ~ App → Core: 3 → 5
// + App → Settings: 1

let added = changes.edges.filter { $0.kind == .added }.map(\.destination)  // ["Settings"]
let updated = old.applying(changes)
let restored = new.applying(changes.reversed)
// snippet.hide
precondition(added == ["Settings"])
precondition(updated.map { new.difference(from: $0).isEmpty } == true)
precondition(restored.map { old.difference(from: $0).isEmpty } == true)
