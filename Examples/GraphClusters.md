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

## Expand groups independently

Bind a set of keys to `expanded:`. A group in the set shows all of its members. Each other group appears once with its name and member count. Tap a summary to expand it or any member to close its group. Other groups keep their current state.

```swift
struct FreightRoute: View {
    @State private var expanded: Set<String> = ["Rail"]
    let route = InlineGraph(edges: [
        ("Quay", "Customs"), ("Customs", "West yard"), ("West yard", "East yard"),
        ("East yard", "Depot"), ("Depot", "Pier"),
    ])

    func region(_ stop: String) -> String {
        switch stop {
        case "Quay", "Customs": "North port"
        case "Depot", "Pier": "South port"
        default: "Rail"
        }
    }

    var body: some View {
        GraphDiagram(route, groupedBy: region, expanded: $expanded)
            .vertexTint { $0.group == "Rail" ? .orange : .indigo }
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.freightHubs.png" width="760" alt="The Rail group shows two yards while each port appears as one summary">

The default layout places each group using `.clustered(by: \.group)`. For more control, pass a layout for the visible vertices. Each descriptor is either `.summary(key)` or `.member(vertex, group: key)`. Both expose `.group` for layouts, tints and backgrounds. Supplying `.onVertexTap` replaces the built-in expansion action.

### Keep the original edge labels

The member builder receives an original vertex. The summary builder receives the key and the original members in vertex list order. The edge builder reads the same descriptors as the source graph. The gateway below hides the connection from Auth to Router while preserving the timings on all four external connections.

```swift
struct Requests: View {
    @State private var expanded: Set<String> = ["Clients", "Storage"]
    let calls = KeyedGraph<String, NoValue, Int> {
        ("Web", "Auth", 11)
        ("Mobile", "Auth", 28)
        ("Auth", "Router", 3)
        ("Router", "Cache", 2)
        ("Router", "Database", 15)
    }

    func tier(_ service: String) -> String {
        switch service {
        case "Web", "Mobile": "Clients"
        case "Cache", "Database": "Storage"
        default: "Gateway"
        }
    }

    var body: some View {
        GraphDiagram(
            calls, groupedBy: tier, expanded: $expanded,
            layout: .clustered(by: \.group, outer: .layered(spacing: 128)) { _ in
                .grid(columns: 1, spacing: 64)
            }
        ) { service in
            Text(service).monospaced()
        } summary: { name, members in
            Label("\(name) · \(members.count)", systemImage: "plus.circle")
        } edge: { call in
            Text("\(calls[call]) ms")
        }
        .edgeTint { calls[$0] > 20 ? .orange : nil }
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.apiRegions.png" width="629" alt="A collapsed gateway between two clients and two storage services, with a slow request highlighted">

When two connections end at the same summary they remain separate. The campus network has two undirected links between buildings. Opening the library reveals which switch each link reaches.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.campusNetwork.png" width="382" alt="Two undirected links between Science and Library, then two links to individual library switches">

For direct access to the visible graph, build `GraphClusterProjection(route, groupedBy: region, expanded: expanded)` with the current set of keys. It drops internal edges of closed groups and preserves every other occurrence in edge list order. Rebuild the projection when the set changes. See the [interactive examples](../Tests/GraphDiagramSnapshotTests/ExpansionExamples.swift) for complete views.

## Combine crossings into one edge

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
