# Editing a graph diagram

A [graph diagram](GraphDiagrams.md) displays your graph. Keep selection, edits and any undo history in the surrounding view or model. The diagram installs gestures only when you opt in. Apply modifiers that take a vertex or edge descriptor before ordinary SwiftUI modifiers such as `.padding()`.

## Open a queue

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.moderation.png" width="432" alt="The Review queue is selected between Inbox and the Publish and Archive queues">

Use the initializer's `selection:` binding for a single vertex. Activating the same vertex twice clears the selection. Add `onVertexTap` to perform an action after the binding changes, or use it alone. Both make the styled vertex a plain SwiftUI button, so keyboard and accessibility activation use the same action. If your vertex builder supplies its own buttons, attach actions directly to those buttons.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct Queues: View {
    @State private var selected: String? = "Review"
    @State private var opened = "Review"
    @FocusState private var focus: String?
    let states = InlineGraph(edges: [
        ("Inbox", "Review"), ("Review", "Publish"), ("Review", "Archive")
    ])

    var body: some View {
        VStack {
            Text("Showing posts in \(opened)")
            GraphDiagram(states, selection: $selected)
                .onVertexTap { opened = $0 }
                .vertexContextMenu { queue in
                    Button("Open \(queue)") { opened = queue }
                }
                .focusedVertex($focus)
            Button("Focus Review") { focus = "Review" }
        }
    }
}
```

Focus and selection are independent. Use `focusedVertex` with a selectable vertex, a tap action or another focusable label. Context menus are available on every supported platform except watchOS.

## Select several vertices or one edge

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.permissions.png" width="337" alt="Design and Research are selected, with their three outgoing connections highlighted">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.ferryCrossing.png" width="482" alt="The selected ferry crossing from Eastport to Muir is highlighted in mint">

A set binding replaces single vertex selection. Tap to toggle a member. With `marquee: true`, drag empty space inside the diagram to replace the set with all vertices whose frames intersect the rectangle. An empty rectangle clears the set. If panning is also enabled, use the space outside the diagram to pan.

```swift
struct CrossingPicker: View {
    @State private var ports: Set<String> = []
    @State private var crossing: SimpleEdge<String>?
    let lanes = InlineGraph(edges: [
        ("Eastport", "Muir"), ("Eastport", "Haven"),
        ("Muir", "Cove"), ("Haven", "Cove")
    ])

    var body: some View {
        GraphDiagram(lanes)
            .vertexSelection($ports, marquee: true)
            .edgeSelection($crossing)
    }
}
```

Edge selection is independent. A custom style receives `isSelected` for the edge and `isIncidentToSelection` for its endpoints. Selection compares descriptors, so equal inline edge values share a highlight. Use a keyed graph with distinct descriptors to select parallel services separately. Use `onEdgeTap` for an action or `edgeContextMenu` for a menu along the route.

## Rearrange vertices and add connections

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.seating.png" width="382" alt="Ava has moved towards Jo while the host seat is pinned">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.patchBay.png" width="462" alt="Audio channels on a grid with small connection handles in their upper-right corners">

Start with a fixed arrangement when adding an edge should leave existing vertices in place. Drag the vertex body to move it. Drag the small handle to another vertex to connect them. The destination must be a different vertex. Releasing in empty space cancels the connection. The app decides which pairs to accept.

```swift
struct Studio: View {
    @State private var offsets: [String: CGSize] = [:]
    @State private var cables = [("Mic", "Preamp"), ("Preamp", "Mixer")]
    let channels = ["Mic", "Preamp", "Monitor", "Synth", "Mixer", "Recorder"]

    var body: some View {
        let graph = InlineGraph(vertices: channels, edges: cables)
        GraphDiagram(graph, layout: .grid(columns: 3, spacing: 52))
            .vertexOffsets($offsets, pinned: ["Mic"])
            .onConnectVertices { source, destination in
                guard !cables.contains(where: { $0 == (source, destination) }) else { return }
                cables.append((source, destination))
            }
            .padding(32)
        Button("Reset positions") { offsets.removeAll() }
    }
}
```

Offsets are measured from each vertex's current layout position in unscaled points. Positive values move right and down. Missing entries start at zero. The diagram previews a drag locally and commits the cumulative offset on release. Pinning prevents drags and preserves any existing offset. A different layout can still move the underlying position. Offsets leave the diagram's ideal size unchanged, so leave space around the diagram for edits.

Use `snapToGrid()` and `vertexAlignmentGuides()` to align vertex centers during a drag. [Editing a diagram](GraphEditing.md) also covers reconnecting edges and undoing changes.

Use `onVertexDrag` to observe a drag or implement a custom gesture response. This example rounds the offset from each vertex’s original position to a multiple of 10 points after the drag ends.

```swift
struct GridEditor: View {
    @State private var offsets: [String: CGSize] = [:]
    let graph = InlineGraph(edges: [("Mic", "Mixer"), ("Mixer", "Speaker")])

    var body: some View {
        GraphDiagram(graph)
            .vertexOffsets($offsets)
            .onVertexDrag { vertex, value in
                // value.location is in the diagram's coordinate space.
            } onEnded: { vertex, _ in
                guard let offset = offsets[vertex] else { return }
                offsets[vertex] = CGSize(
                    width: (offset.width / 10).rounded() * 10,
                    height: (offset.height / 10).rounded() * 10
                )
            }
    }
}
```

Without a `vertexOffsets` binding the callbacks alone determine what changes. Dragging, marquee selection and connection handles are unavailable on tvOS. Tap selection remains available.

## Inspect a reading

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.sensorReadout.png" width="399" alt="A 5.2 degree reading appears under the probe beneath the pointer">

On macOS, iOS and visionOS, `onVertexHover` and `onEdgeHover` pass the descriptor and a Boolean indicating whether the pointer entered or left the target. Clear the reading only when the exiting vertex still owns it.

```swift
struct SensorReadings: View {
    @State private var hovered: String?
    let probes = InlineGraph(edges: [("Hub", "North"), ("Hub", "South")])

    var body: some View {
        GraphDiagram(probes)
            .onVertexHover { id, inside in
                if inside { hovered = id }
                else if hovered == id { hovered = nil }
            }
            .vertexTint { $0 == hovered ? .orange : .mint }
    }
}
```

[See the complete gallery examples](../Tests/GraphDiagramSnapshotTests/InteractionExamples.swift).

## Navigate a large diagram

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.warehouseReader.png" width="510" alt="Warehouse diagram with controls to focus the cold room, zoom in or out and fit the whole route">

Place one diagram in a `GraphDiagramReader` to navigate from surrounding controls. Give the diagram a frame for the viewport. The reader needs equatable edge descriptors so it can observe changes to the edge list. Its proxy starts empty and updates after the diagram is measured.

```swift
struct Depot: View {
    let lanes = InlineGraph(edges: [
        ("Inbound", "Sort"), ("Sort", "Shelves"), ("Sort", "Cold room"),
        ("Shelves", "Dispatch"), ("Cold room", "Dispatch")
    ])

    var body: some View {
        GraphDiagramReader(lanes) { proxy in
            VStack {
                GraphDiagram(lanes)
                    .graphPannable()
                    .graphZoomable(0.5 ... 4)
                    .frame(height: 220)
                HStack {
                    Button("Cold room") { proxy.focus(on: "Cold room", scale: 2) }
                    Button("Zoom in") { proxy.zoom(by: 1.25) }
                    Button("Fit") { proxy.zoomToFit(padding: 16) }
                    Button("Reset") { proxy.resetViewport() }
                }
            }
        }
    }
}
```

`focus(on:)` brings a vertex to the center. For an arbitrary point, use `center(on:)`. Zooming keeps the center in place. `zoomToFit` includes vertices dragged outside the original bounds, subject to the zoom limits. `resetViewport` restores the original center and natural scale within those limits. The reader's controls work without enabling gesture modifiers. Dragging to pan is available except on tvOS. Pinching to zoom is available on macOS, iOS and visionOS.

Use `proxy.frame(of:)`, `proxy.vertex(at:)` and `proxy.path(of:)` to measure the diagram. A point in the proxy starts at the top leading corner, in unscaled points, so the same coordinate works with SwiftUI's `position(_:)`. Equal edge descriptors return the first route. Use `path(at:)` with an index into `proxy.edges` for a specific occurrence. For a decoration inside the diagram, `graphOverlay` and `graphBackground` give you that geometry directly, without a reader.
