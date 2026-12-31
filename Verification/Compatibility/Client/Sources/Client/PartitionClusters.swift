import Graphs
#if os(macOS) && compiler(>=6.2) && !RELEASED_0_12_0
    import GraphsSwiftUI
    import SwiftUI
#endif

#if os(macOS) && compiler(>=6.2)
    @MainActor
#endif
func partitionClusters() {
    let groups = VertexPartition(groups: [[0, 1]])
    precondition(groups.groupIndex(for: 0) == 0)
    precondition(groups.groupIndex(for: 2) == nil)

    #if os(macOS) && compiler(>=6.2) && !RELEASED_0_12_0
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let diagram = GraphDiagram(graph, layout: .grid(columns: 3, spacing: 52))
        _ = diagram.graphClusters(by: groups, padding: 18) { _ in Color.clear }
        _ = diagram.graphClusters(by: graph.vertexMap { groups.groupIndex(for: $0) }) { _ in Color.clear }
        print("Verified swiftUIClusters()")
    #endif
    print("Verified \(#function)")
}
