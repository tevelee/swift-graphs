# Highlighting graph results

A [graph diagram](GraphDiagrams.md) can draw a path returned by a search, tint components or read colors from property maps. Highlights leave selection and the layout unchanged.

## Follow a path

Pass a search result directly to `highlight`. The unweighted query below chooses the route with the fewest edges. A missing path leaves the diagram unchanged, even with dimming enabled.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct StationTransfer: View {
    let walkways = InlineGraph(edges: [
        ("Platform", "Ramp"), ("Ramp", "Exit"),
        ("Platform", "Lift"), ("Lift", "Hall"), ("Hall", "Exit"),
    ])

    var body: some View {
        let route = walkways.shortestPath(from: "Platform", to: "Exit")
        GraphDiagram(walkways)
            .highlight(route, tint: .teal)
            .dimUnhighlighted()
    }
}
```

For travel times, use `trip.shortestPath(from: "Central", to: "Terminal", weight: .value)` with a `WeightedGraph<String, UInt>` and the Pathfinding trait. To display a booked itinerary, use `GraphPath(from:edges:in:)` with the booked edge descriptors in travel order.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.expressRoute.png" width="559" alt="The 16-minute express and 5-minute shuttle are highlighted, with the parallel 28-minute service dimmed">

Path and edge highlights use hashable edge descriptors. A keyed graph gives parallel services distinct descriptors. Equal descriptors in an inline graph share one highlight across all their occurrences.

## Combine highlights

Add vertices or edges independently. The last highlight wins wherever two highlights overlap. In this example the two routes share a foyer and the last corridor. A third color marks the shared part.

```swift
struct Theater: View {
    let halls = InlineGraph(edges: [
        ("Balcony", "Stairs"), ("Stairs", "Foyer"), ("Stalls", "Aisle"),
        ("Aisle", "Foyer"), ("Foyer", "Plaza"),
    ])

    var body: some View {
        let balcony = halls.shortestPath(from: "Balcony", to: "Plaza")
        let stalls = halls.shortestPath(from: "Stalls", to: "Plaza")
        let common = halls.edges().filter { $0.source == "Foyer" }
        GraphDiagram(halls)
            .highlight(balcony, tint: .cyan)
            .highlight(stalls, tint: .orange)
            .highlight(vertices: ["Foyer", "Plaza"], tint: .mint)
            .highlight(edges: common, tint: .mint)
            .graphDiagramStyle(.flowchart)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.evacuation.png" width="514" alt="A blue and an orange route converge at the foyer, then share a green corridor">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.maintenanceWindow.png" width="450" alt="One database replica and its two connections highlighted for maintenance">

`dimUnhighlighted()` applies 25% opacity to vertices and edges outside the combined highlights, including their labels. Supply a value such as `0.5` to leave more context visible. Dimming starts with the first nonempty highlight.

## Color components

Use a `VertexPartition` to give each group a color and draw a background around its members. With the Connectivity trait you can obtain the same input from `radios.connectedComponents().partition`. For directed cycles, use `stronglyConnectedComponents().partition`.

```swift
struct RadioLinks: View {
    let radios = InlineGraph(edges: [("Bay", "Cove"), ("Cove", "Pier"), ("Peak", "Pass"), ("Pass", "Lake")])
    let sites = VertexPartition(groups: [["Bay", "Cove", "Pier"], ["Peak", "Pass", "Lake"]])

    var body: some View {
        let colors = [Color.cyan, .orange]
        GraphDiagram(radios.indexingIncomingEdges().undirected(), layout: .grid(columns: 3, spacing: 52))
            .colorByComponent(sites, palette: colors)
            .graphClusters(by: sites, padding: 14) { index in
                Capsule().fill(colors[index].opacity(0.08))
            }
            .graphDiagramStyle(.network)
            .padding(14)
    }
}
```

The palette repeats in group order. An edge gets its component color only when both endpoints belong to the same group. Crossing edges and unassigned vertices keep the style’s usual appearance. Cluster content receives the original group index, skipping groups with no visible members.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.relayIslands.png" width="379" alt="Two isolated chains of relays with separate colors and cluster backgrounds">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.importCycles.png" width="552" alt="A neutral arrow joins two differently colored dependency cycles">

## Read colors from property maps

Use `mapValues` to turn readings into colors. A dictionary’s `propertyMap` supplies optional colors for a sparse set of overrides. In both cases the keys are the original descriptors.

```swift
struct ColdStorage: View {
    let chain = InlineGraph(edges: [(0, 1), (1, 2), (3, 4), (4, 5)])
    let readings = [3, 4, 4, 4, 8, 6]

    var body: some View {
        let batch = chain.vertexMap { $0 < 3 ? "Batch A" : "Batch B" }
        let temperature = chain.vertexMap { readings[$0] }
        let colors = temperature.mapValues { $0 > 5 ? Color.orange : .teal }
        let links = chain.edgeMap { colors[$0.destination] }
        GraphDiagram(chain, layout: .grid(columns: 3, spacing: 54)) { id in
            Text("\(temperature[id]) °C")
        }
        .vertexTint(colors)
        .edgeTint(links)
        .graphClusters(by: batch) { name in
            RoundedRectangle(cornerRadius: 14)
                .fill(.gray.opacity(0.08))
                .overlay(alignment: .top) { Text(name).font(.caption).offset(y: -8) }
        }
        .padding(24)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.coldChain.png" width="554" alt="Two batches pass through a chiller, truck and depot, with warmer readings in orange">

Highlights take priority over explicit tints. A missing tint falls back to the component color and then the style. Component colors and tints alone leave the diagram at full opacity.

[Explore the six examples](../Tests/GraphDiagramSnapshotTests/HighlightExamples.swift) or [add annotations and nested groups](GraphAnnotations.md).
