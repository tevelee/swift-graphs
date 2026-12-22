import Graphs

private enum Module: VertexProperty { static let defaultValue = "" }
private enum Calls: EdgeProperty { static let defaultValue = 0 }

extension VertexProperties {
    fileprivate var module: String {
        get { self[Module.self] }
        set { self[Module.self] = newValue }
    }
}

/// Clients written for a release without a result call these as statements, and pass them as closures that return nothing.
func labeledEdges() {
    var graph = AdjacencyList()
    graph.addEdges(providing: \.module, edges: [("App", "Core"), ("App", "UI")])
    graph.addEdges(providing: \.module) {
        ("Tests", "Fixtures")
    }
    graph.addEdges(providing: \.module, edges: [("Tool", "Parser", { $0[Calls.self] = 4 })])

    func update(_ graph: inout AdjacencyList, _ body: (inout AdjacencyList) -> Void) { body(&graph) }
    update(&graph) { $0.addEdges(providing: \.module, edges: [("Docs", "Images")]) }

    precondition(graph.vertices().map { graph[$0].module } == ["App", "Core", "UI", "Tests", "Fixtures", "Tool", "Parser", "Docs", "Images"])
    precondition(graph.edges().map { graph[$0][Calls.self] } == [0, 0, 0, 4, 0])
    print("Verified \(#function)")
}
