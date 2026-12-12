import Graphs

struct Module { var version: Int }
var modules = KeyedGraph<String, Module, Void>()
modules["App"] = Module(version: 1)
modules["Core"] = Module(version: 4)
modules.addEdge(from: "App", to: "Core", value: ())
modules["Core"]?.version = 5
let affected = modules.reversed().reachableVertices(from: "Core")
print(affected.sorted())  // ["App", "Core"]
// snippet.hide
precondition(affected == ["Core", "App"])
