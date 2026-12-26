#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var systemMap: some View {
            Panel("Search indexing", subtitle: "Two clients submit updates to the indexing queue") {
                let updates = InlineGraph(edges: [
                    ("Web", "API"), ("Mobile", "API"), ("API", "Queue"),
                    ("Queue", "Index"), ("Queue", "Archive"),
                ])
                let service: (String) -> String = { name in
                    switch name {
                        case "Web", "Mobile": "Clients"
                        case "API", "Queue": "Ingestion"
                        default: "Storage"
                    }
                }
                let layout = GraphDiagramLayout<String>.clustered(by: service) { group in
                    group == "Ingestion" ? .layered(spacing: 32) : .grid(columns: 1, spacing: 22)
                }
                GraphDiagram(updates, layout: layout)
                    .graphClusters(by: service, padding: 18) { name in
                        ClusterBox(title: name, color: name == "Ingestion" ? .indigo : .teal)
                    }
                    .vertexTint { service($0) == "Ingestion" ? .indigo : .teal }
                    .graphDiagramStyle(.compact)
                    .padding(22)
            }
        }

        var nestedStudio: some View {
            Panel("Live broadcast", subtitle: "Two stage mixes feed the broadcast desk", dark: true) {
                let signals = InlineGraph(edges: [
                    ("Lead", "Vocals"), ("Choir", "Vocals"), ("Guitar", "Band"), ("Bass", "Band"),
                    ("Vocals", "Master"), ("Band", "Master"), ("Master", "Stream"),
                ])
                let vocals = ["Lead", "Choir", "Vocals"]
                let band = ["Guitar", "Bass", "Band"]
                let bus: (String) -> String = { vocals.contains($0) ? "Vocals" : "Band" }
                let stage = GraphDiagramLayout<String>.clustered(by: bus, outer: .grid(columns: 1, spacing: 40)) { mix in
                    .tree(root: mix, axis: .horizontal).spacing(46).siblingSpacing(14).reversed()
                }
                let desk: (String) -> String = { vocals.contains($0) || band.contains($0) ? "Stage" : "Broadcast" }
                let layout = GraphDiagramLayout<String>.clustered(by: desk, outer: .layered(spacing: 106)) { name in
                    name == "Stage" ? stage : .layered(spacing: 38)
                }
                GraphDiagram(signals, layout: layout.edgeRouting(.curved))
                    .vertexTint { desk($0) == "Broadcast" ? .orange : .mint }
                    .graphCluster(vocals) { RoundedRectangle(cornerRadius: 12).fill(.mint.opacity(0.1)) }
                    .graphCluster(band) { RoundedRectangle(cornerRadius: 12).fill(.mint.opacity(0.1)) }
                    .graphClusters(by: desk, padding: 32) { name in
                        ClusterBox(title: name, color: name == "Stage" ? .mint : .orange)
                    }
                    .graphDiagramStyle(.compact)
                    .padding(38)
            }
        }

        var expandableOrders: some View {
            Panel("Order dispatch", subtitle: "Open the warehouse to see each step") {
                VStack(spacing: 34) {
                    DispatchOrder(expanded: false)
                    DispatchOrder(expanded: true)
                }
            }
        }
    }

    @available(macOS 13, *)
    private struct ClusterBox: View {
        let title: String
        let color: Color

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 16)
            shape.fill(color.opacity(0.06))
                .overlay { shape.strokeBorder(color.opacity(0.5)) }
                .overlay(alignment: .top) {
                    Text(title).font(.caption.bold()).fixedSize()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.background, in: Capsule())
                        .offset(y: -9)
                }
        }
    }

    @available(macOS 13, *)
    private struct DispatchOrder: View {
        @State var expanded: Bool
        let order = InlineGraph(edges: [
            ("Paid", "Pick"), ("Pick", "Pack"), ("Pack", "Label"), ("Label", "Shipped"),
        ])
        let warehouse = ["Pick", "Pack", "Label"]

        var body: some View {
            let partition = VertexPartition(groups: [["Paid"], warehouse, ["Shipped"]])
            if expanded {
                let grouped = GraphDiagramLayout<String>.clustered(by: partition.groupIndex, outer: .layered(spacing: 62)) { _ in
                    .layered(spacing: 28)
                }
                GraphDiagram(order, layout: grouped)
                    .vertexTint { warehouse.contains($0) ? .teal : .indigo }
                    .graphCluster(warehouse, padding: 16) { ClusterBox(title: "Warehouse", color: .teal) }
                    .onVertexTap { if warehouse.contains($0) { expanded = false } }
                    .graphDiagramStyle(.compact)
                    .padding(.vertical, 24)
            } else {
                let summary = order.quotient(by: partition)
                GraphDiagram(summary, layout: .layered(spacing: 62)) { group in
                    if group == 1 {
                        Label("Warehouse", systemImage: "plus.circle.fill")
                    } else {
                        Text(summary[group]?.first ?? "")
                    }
                }
                .vertexTint { $0 == 1 ? .teal : .indigo }
                .onVertexTap { if $0 == 1 { expanded = true } }
            }
        }
    }
#endif
