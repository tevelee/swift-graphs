# Arranging subsystems in a graph diagram

Use `.clustered(by:layout:)` to give each subsystem its own [layout](GraphLayouts.md). SwiftUI measures the vertices, arranges them within each group, then positions the groups using their measured bounds. The arrows still connect the original vertices.

## Give each group its own layout

Two clients send updates to an API. The ingestion service queues each update for two storage systems. The clients and storage systems fit in columns, while the API and queue read from left to right.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.systemMap.png" width="519" alt="Web and Mobile feed an API and Queue in the center, with Index and Archive on the right">

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct SearchIndex: View {
    let updates = InlineGraph(edges: [
        ("Web", "API"), ("Mobile", "API"), ("API", "Queue"),
        ("Queue", "Index"), ("Queue", "Archive"),
    ])

    func service(_ vertex: String) -> String {
        switch vertex {
        case "Web", "Mobile": "Clients"
        case "API", "Queue": "Ingestion"
        default: "Storage"
        }
    }

    var body: some View {
        let layout = GraphDiagramLayout<String>.clustered(by: service) { group in
            group == "Ingestion" ? .layered(spacing: 32) : .grid(columns: 1, spacing: 22)
        }
        GraphDiagram(updates, layout: layout)
            .graphClusters(by: service, padding: 18) { name in
                let color = name == "Ingestion" ? Color.indigo : .teal
                RoundedRectangle(cornerRadius: 16).fill(color.opacity(0.1))
            }
            .graphDiagramStyle(.compact)
            .padding(22)
    }
}
```

Using the same key for `.clustered` and `.graphClusters` keeps placement and background decoration in sync. The first arranges the views. The second draws behind them. Leave enough space between groups for backgrounds and annotations.

## Nest one layout inside another

The stage has two mixing buses. Each uses a horizontal tree with the mix on the right. A one-column grid stacks the buses. The outer layout places the stage beside the broadcast desk.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.nestedStudio.png" width="544" alt="Two groups of stage inputs feed separate mixes, then converge on Master and Stream in the broadcast group">

```swift
func broadcastLayout() -> GraphDiagramLayout<String> {
    let vocals = ["Lead", "Choir", "Vocals"]
    let band = ["Guitar", "Bass", "Band"]
    let bus: (String) -> String = { vocals.contains($0) ? "Vocals" : "Band" }
    let stage = GraphDiagramLayout<String>.clustered(by: bus, outer: .grid(columns: 1, spacing: 40)) { mix in
        .tree(root: mix, axis: .horizontal).spacing(46).siblingSpacing(14).reversed()
    }
    let desk: (String) -> String = { vocals.contains($0) || band.contains($0) ? "Stage" : "Broadcast" }
    return .clustered(by: desk, outer: .layered(spacing: 106)) { name in
        name == "Stage" ? stage : .layered(spacing: 38)
    }
}
```

The outer layout receives the group keys in first appearance order and one connection for each edge that crosses groups. An inner layout sees only its members and their internal edges. Set spacing and alignment on each layout separately. The diagram shares one routing preference, so use `broadcastLayout().edgeRouting(.curved)` to draw curves throughout.

## Collapse and expand a subsystem

Use a `VertexPartition` to identify the warehouse steps. Pass its `groupIndex` method to the clustered layout for the detailed view. The summary uses `quotient(by:)` to combine each group into one vertex, dropping internal edges and collecting crossings between the same groups.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.expandableOrders.png" width="483" alt="A single Warehouse vertex expands into Pick, Pack and Label between Paid and Shipped">

```swift
struct Order: View {
    @State private var expanded = false
    let warehouse = ["Pick", "Pack", "Label"]
    let order = InlineGraph(edges: [
        ("Paid", "Pick"), ("Pick", "Pack"), ("Pack", "Label"), ("Label", "Shipped"),
    ])

    var body: some View {
        let partition = VertexPartition(groups: [["Paid"], warehouse, ["Shipped"]])
        if expanded {
            let layout = GraphDiagramLayout<String>.clustered(by: partition.groupIndex) { _ in
                .layered(spacing: 28)
            }
            GraphDiagram(order, layout: layout)
                .onVertexTap { if warehouse.contains($0) { expanded = false } }
        } else {
            let summary = order.quotient(by: partition)
            GraphDiagram(summary) { group in
                Text(group == 1 ? "Warehouse" : summary[group]?.first ?? "")
            }
            .onVertexTap { if $0 == 1 { expanded = true } }
        }
    }
}
```

Tap Warehouse to see the three steps. Tap any warehouse step to return to the summary. The [complete examples](../Tests/GraphDiagramSnapshotTests/ClusterExamples.swift) include the group titles, backgrounds and both disclosure states.
