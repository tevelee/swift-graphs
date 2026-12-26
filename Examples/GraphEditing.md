# Editing a diagram with undo and redo

A [graph diagram](GraphDiagrams.md) can preview a move, snap to a grid and let people reroute an edge. Your app owns the changes. Keep positions and connections together in a `GraphEditHistory` when you want a single undo stack.

## Align the vertices

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.lightingGrid.png" width="504" alt="Key and fill lights aligned on a 20 point grid above a subject and a locked camera">

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct LightingPlan: View {
    @State private var offsets: [String: CGSize] = [:]
    let lights = InlineGraph(edges: [
        ("Key", "Subject"), ("Fill", "Subject"), ("Camera", "Subject")
    ])

    var body: some View {
        GraphDiagram(lights)
            .vertexOffsets($offsets, pinned: ["Camera"])
            .snapToGrid(spacing: 20)
            .vertexAlignmentGuides()
            .graphBackground { _ in GraphGrid(.lines, spacing: 20) }
    }
}
```

`snapToGrid` moves the **center** of the dragged vertex to the nearest grid intersection. It uses the same spacing and half-cell inset as `GraphGrid`. Both default to 16 points with a minimum spacing of four points. Showing the grid is optional. Only the vertex being dragged moves.

`vertexAlignmentGuides` looks for nearby vertex centers, including pinned vertices. As the dragged center comes within six points of another row or column, a guide appears and the center aligns with it. Set `tolerance:` to adjust the distance. The nearest match wins independently on each axis. A guide takes priority over grid snapping on its axis. All distances are in unscaled diagram points.

Both modifiers work with `vertexOffsets`. The binding receives a single edit when the drag finishes. A cancelled drag leaves it unchanged.

## Reroute a connection

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.mixingDesk.png" width="410" alt="A selected connection from Vocals to Main has a draggable ring at each endpoint">

Use `onReconnectEdge` for existing edges. With `edgeSelection`, only selected edges show handles. Without it, every edge gets two handles. Drag either ring onto a vertex to propose a change. The callback receives the original edge, the end being moved (`.source` or `.destination`) and the new vertex. Releasing in empty space cancels the edit.

The app decides whether a proposed connection is valid. For example, a mixer can restrict sources to inputs and destinations to outputs. Use distinct descriptors for parallel connections you need to edit independently. The [mixer example](../Tests/GraphDiagramSnapshotTests/EditorExamples.swift) keeps the edited connection selected after replacing its descriptor.

## Undo moves and changes to a route

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.deliveryHistory.png" width="384" alt="A route with two connected legs and Undo and Redo controls after removing the last leg">

Keep stable vertex names and an explicit layout so an edge edit preserves the arrangement. This example rejects loops and duplicate legs. The filled dots create connections. Select a leg to move one of its endpoints.

```swift
struct CourierEditor: View {
    struct Route: Equatable {
        var offsets: [String: CGSize] = [:]
        var legs = [SimpleEdge(source: "Depot", destination: "Quay")]
    }

    @State private var history = GraphEditHistory(Route())
    @State private var selected: SimpleEdge<String>?

    var body: some View {
        let stops = ["Depot", "Quay", "Park", "Market"]
        let route = InlineGraph(vertices: stops, edges: history.value.legs)
        VStack(spacing: 24) {
            GraphDiagram(route, layout: .grid(columns: 2, spacing: 64))
                .vertexOffsets($history.value.offsets, pinned: ["Depot"])
                .vertexAlignmentGuides()
                .edgeSelection($selected)
                .onConnectVertices { from, to in
                    let leg = SimpleEdge(source: from, destination: to)
                    guard !history.value.legs.contains(leg) else { return }
                    history.value.legs.append(leg)
                }
                .onReconnectEdge { leg, endpoint, vertex in
                    guard let index = history.value.legs.firstIndex(of: leg) else { return }
                    let from = endpoint == .source ? vertex : leg.source
                    let to = endpoint == .destination ? vertex : leg.destination
                    let replacement = SimpleEdge(source: from, destination: to)
                    guard from != to, !history.value.legs.contains(replacement) else { return }
                    history.value.legs[index] = replacement
                    selected = replacement
                }
            HStack {
                Button("Undo") { history.undo(); selected = nil }.disabled(!history.canUndo)
                Button("Redo") { history.redo(); selected = nil }.disabled(!history.canRedo)
            }
        }
        .padding()
    }
}
```

Choose an equatable value type for your history. Keep transient state such as selection outside it. Each distinct value adds one undo step. To group changes, such as removing a stop and all its incident legs, mutate both in one `history.edit { route in … }` closure. A new edit after undo clears the redo stack. Identical writes leave it intact.

The default history holds 100 previous values. Set `limit:` to bound the number of saved states for a large document. The history is local to your view. If the app already owns an undo manager, use the same [bindings and callbacks](GraphInteraction.md) to record changes there instead.

The drag examples run on macOS, iOS, watchOS and visionOS.
