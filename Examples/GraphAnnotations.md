# Annotating a graph diagram

Use a [graph diagram](GraphDiagrams.md) for the vertices and edges. Annotations add context to the finished layout. A label can move with one vertex, a cluster can enclose several, and a custom background can span an entire layer.

## Place a label beside a vertex

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct Crossing: View {
    let route = InlineGraph(edges: [("Marina", "Sandbar"), ("Sandbar", "Buoy 8"), ("Buoy 8", "Haven")])

    var body: some View {
        GraphDiagram(route, layout: .layered(spacing: 44))
            .graphAnnotation(at: "Sandbar", position: .bottom) { Text("06:35") }
            .graphAnnotation(at: "Sandbar", spacing: 10) {
                Label("Shallow water", systemImage: "water.waves")
                    .font(.caption.bold()).foregroundStyle(.orange)
            }
            .padding(.vertical, 24)
    }
}
```

The position defaults to `.top`. Put labels on `.bottom`, `.leading` or `.trailing` to keep connecting lines clear. The gap defaults to six points. Both the label and its gap sit outside the styled vertex. If the graph no longer contains that vertex, its label disappears.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.tideTimes.png" width="485" alt="A shallow water warning above the sandbar, with crossing times under each stop">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.captionSides.png" width="510" alt="Temperature labels on all four sides of a network of weather sensors">

## Group vertices by a property

A cluster gives its background view the bounding rectangle of its members, expanded by 12 points on each side by default. Use a closure or key path to group the whole diagram. Here the same site map supplies a name for each row and a tint for each vertex.

```swift
struct Backups: View {
    let nodes = InlineGraph(edges: [(0, 1), (1, 2), (3, 4), (4, 5)])

    var body: some View {
        let site = nodes.vertexMap { $0 < 3 ? "Dublin" : "Paris" }
        let devices = ["Gateway", "Storage", "Archive"]
        GraphDiagram(nodes, layout: .grid(columns: 3, spacing: 64)) { id in
            Text(devices[id % 3])
        }
        .graphClusters(by: { site[$0] }, padding: 16) { name in
            let color: Color = name == "Dublin" ? .teal : .indigo
            RoundedRectangle(cornerRadius: 16)
                .fill(color.opacity(0.08))
                .overlay(alignment: .top) {
                    Text(name).font(.caption.bold()).offset(y: -8)
                }
        }
        .vertexTint { site[$0] == "Dublin" ? .teal : .indigo }
        .padding(26)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.serverRooms.png" width="532" alt="A separate band for the gateway, storage and archive in each site">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.modelLayers.png" width="514" alt="Three clusters surround the inputs, scoring rules and output of a risk model">

Grouping preserves all vertex positions. The same rectangle can enclose unrelated vertices if the members are spread across the diagram. Use a grid, order siblings with `.ordered(by:)`, or supply positions to keep groups together.

## Nest clusters

Use `graphCluster` for one set of members. Apply it again for a containing group, with more padding. Later backgrounds draw farther back. The two sets can overlap. Missing members are ignored, and an empty cluster draws nothing.

```swift
struct MixingDesk: View {
    let audio = InlineGraph(edges: [
        ("Kick", "Drums"), ("Snare", "Drums"), ("Drums", "Mix"),
        ("Bass", "Mix"), ("Mix", "Main"),
    ])

    var body: some View {
        let drums = ["Kick", "Snare", "Drums"]
        GraphDiagram(audio, layout: .layered(spacing: 76, siblingSpacing: 42))
            .graphCluster(drums, padding: 12) {
                RoundedRectangle(cornerRadius: 12).fill(.orange.opacity(0.12))
            }
            .graphCluster(drums + ["Bass", "Mix"], padding: 32) {
                RoundedRectangle(cornerRadius: 24).strokeBorder(.mint)
            }
            .padding(32)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.soundStage.png" width="551" alt="The percussion section sits inside the band mix and the main output sits outside both clusters">

## Collapse and expand a group

The app owns the disclosure state. Tap either check to fold the review stage, then tap Review to expand it. The original graph is always available. Its `quotient(by:)` groups the crossing edges, so a single arrow can report how many links it represents.

```swift
struct EditorialDesk: View {
    @State private var expanded = true
    let workflow = InlineGraph(edges: [
        ("Draft", "Facts"), ("Draft", "Copy"), ("Facts", "Publish"), ("Copy", "Publish"),
    ])

    var body: some View {
        let checks = ["Facts", "Copy"]
        if expanded {
            GraphDiagram(workflow, layout: .layered(spacing: 92))
                .graphCluster(checks) { RoundedRectangle(cornerRadius: 16).strokeBorder(.indigo) }
                .onVertexTap { if checks.contains($0) { expanded = false } }
                .padding(12)
        } else {
            let partition = VertexPartition(groups: [["Draft"], checks, ["Publish"]])
            let folded = workflow.quotient(by: partition)
            GraphDiagram(folded, layout: .layered(spacing: 90)) { group in
                Text(group == 1 ? "Review" : folded[group]?.first ?? "")
            } edge: { edge in
                Text("\(folded[edge].count) links")
            }
            .onVertexTap { if $0 == 1 { expanded = true } }
        }
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.foldedWorkflow.png" width="474" alt="The draft splits into two review checks, which collapse into one vertex with two incoming and two outgoing links">

Include every vertex you want to keep in the partition. Give each uncollapsed vertex its own group. Edges within a group or touching an unassigned vertex disappear from the quotient.

## Draw custom lines, regions and labels

`graphBackground` draws behind the edges and `graphOverlay` draws above the vertices. Both supply the same diagram coordinates. Use `frame(of:)` for a vertex or a sequence of vertices. The border below stays halfway between two stations even when their labels change size.

```swift
struct Border: View {
    let route = InlineGraph(edges: [("Wien", "Hohenau"), ("Hohenau", "Břeclav"), ("Břeclav", "Brno")])

    var body: some View {
        GraphDiagram(route)
            .graphBackground { proxy in
                if let west = proxy.frame(of: "Hohenau"), let east = proxy.frame(of: "Břeclav") {
                    let border = (west.maxX + east.minX) / 2
                    Path { path in
                        path.move(to: CGPoint(x: border, y: proxy.bounds.minY - 16))
                        path.addLine(to: CGPoint(x: border, y: proxy.bounds.maxY + 16))
                    }
                    .stroke(.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                }
            }
            .padding(.vertical, 16)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.borderCrossing.png" width="559" alt="A dashed line divides the Austrian and Czech stops">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.warehouse.png" width="381" alt="A packing line with a labeled background rectangle for each layer">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.bikeLoop.png" width="289" alt="Total cycling distance in the center of a loop with a wide highlight behind the next leg">

Annotations and cluster backgrounds let gestures pass through. Use a custom overlay for interactive controls. None of these decorations reserve layout space. Increase the layout spacing between vertices and add outer padding for content that extends beyond the bounds.

[See all nine examples](../Tests/GraphDiagramSnapshotTests/AnnotatedExamples.swift), including the full-width layer bands and the route highlight drawn with `path(of:)`.
