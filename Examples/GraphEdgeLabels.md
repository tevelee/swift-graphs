# Placing edge labels

A [graph diagram](GraphDiagrams.md) normally centers each label on the visible line. Use `edgeLabelPosition()` to measure the labels and include them in the diagram’s bounds. This leaves the vertices in their chosen layout.

## Choose a position

The fraction runs from the source at `0` to the destination at `1`. On a directed edge the usable line ends at the base of the arrowhead. Values outside this range are clamped. The optional offset is in diagram points.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct FlightConnections: View {
    let flights = InlineGraph(edges: [("Vienna", "Berlin"), ("Berlin", "Oslo")])

    var body: some View {
        GraphDiagram(flights, layout: .layered(spacing: 160), edge: { leg in
            Text(leg.source == "Vienna" ? "Check in" : "Baggage")
        })
        .edgeLabelPosition { leg in
            let first = leg.source == "Vienna"
            return GraphEdgeLabelPosition(
                first ? 0.24 : 0.76,
                offset: CGSize(width: 0, height: first ? -16 : 16)
            )
        }
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.transferWindow.png" width="575" alt="Check in appears near Vienna and baggage near Oslo, on opposite sides of the route">

## Follow the direction of travel

Supply one position for every edge with `.edgeLabelPosition(0.35, offset: CGSize(width: 0, height: -14))`. For a sloped or curved connection, `followsEdge` rotates the label along the local tangent. The text stays upright on the return trip.

```swift
struct Footpaths: View {
    let paths = InlineGraph(edges: [("Cabin", "Pass"), ("Lake", "Pass")])

    var body: some View {
        let trails = paths.indexingIncomingEdges().undirected()
        let centers = ["Cabin": CGPoint(x: 0, y: 146), "Pass": .init(x: 204, y: 0), "Lake": .init(x: 408, y: 112)]
        GraphDiagram(trails, layout: .positioned { centers[$0, default: .zero] }, edge: { edge in
            Text(trails.source(of: edge) == "Cabin" ? "3.2 km" : "2.6 km")
        })
        .edgeLabelPosition(followsEdge: true)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.alpineTrail.png" width="533" alt="Two distances follow opposite slopes on the way up to a mountain pass">

## Leave room for captions

```swift
struct CourierQuotes: View {
    let quotes = KeyedGraph<String, NoValue, String> {
        ("Shop", "Home", "Bike  ·  €6")
        ("Shop", "Home", "Express  ·  €9")
        ("Shop", "Home", "Saver  ·  €4")
    }

    var body: some View {
        GraphDiagram(quotes, layout: .layered(spacing: 196), edge: { option in
            Text(quotes[option]).frame(width: 104, height: 32)
                .background(.background, in: Capsule())
        })
        .edgeLabelPosition()
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.parallelQuotes.png" width="385" alt="Three separate fare labels between the same two vertices">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.feedbackLoop.png" width="463" alt="A retry caption above a self-loop with clearance above the render job">

The diagram processes labels in edge order. When a caption overlaps a vertex, an arrowhead or an earlier caption, it takes the shorter of the available horizontal and vertical shifts. The diagram reserves space for the resulting rectangles, including rotated labels. Increase the layout spacing or supply a per-edge offset if a caption moves too far from its line.

Styles using `configuration.stroke` get the placement automatically. For a custom drawing, apply `.rotationEffect(configuration.labelAngle)` and then `.position(configuration.labelPosition)` to the label. The diagram measures a hidden copy at its ideal size with the caption font. Keep side effects and state outside the label view.

## Keep crossing routes and annotations clear

With `edgeLabelPosition()`, a label can slide along its own route to clear a crossing. For bends and curves, the diagram checks the bounding rectangles of short sections. This lets a label sit inside a loop or between two branches. The approximation can leave a little extra space, particularly on long diagonals.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.crossingRoutes.png" width="510" alt="The ferry times slide away from a crossing, each staying on its own route">

Labels also avoid the measured bounds of `graphAnnotation` views, regardless of modifier order. The diagram measures a hidden copy of these views when edge label placement is active.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.platformNotice.png" width="540" alt="The trip time moves clear of an orange platform notice attached to Market">

For a custom overlay or background, give the diagram the rectangles to keep clear. This example shares one rectangle between the label placement and the overlay.

```swift
private func dispatchMarker(in bounds: CGRect) -> CGRect {
    CGRect(x: bounds.midX - 24, y: bounds.midY - 52, width: 48, height: 104)
}

struct DispatchDeadline: View {
    let parcels = InlineGraph(edges: [("Depot", "Airport")])

    var body: some View {
        GraphDiagram(parcels, layout: .layered(spacing: 296), edge: { _ in Text("45 min") })
            .edgeLabelObstacles { proxy in [dispatchMarker(in: proxy.bounds)] }
            .graphOverlay { proxy in
                let marker = dispatchMarker(in: proxy.bounds)
                VStack(spacing: 5) {
                    Text("18:00").font(.callout.bold().monospacedDigit())
                    Rectangle().frame(width: 2)
                }
                .foregroundStyle(.orange)
                .frame(width: marker.width, height: marker.height)
                .position(x: marker.midX, y: marker.midY)
            }
            .edgeLabelPosition()
            .padding(.vertical, 40)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.dispatchWindow.png" width="510" alt="The 45 minute label moves beside a custom dispatch deadline marker">

Each call to `edgeLabelObstacles` adds rectangles in the proxy’s local coordinates. For a region that moves with a vertex, derive the rectangle from `proxy.frame(of:)`. SwiftUI can measure the diagram off the main actor, so this modifier requires sendable descriptors and a sendable closure. Capture values and read geometry without changing state. Add padding for artwork beyond the diagram bounds.

[Explore the placement examples](../Tests/GraphDiagramSnapshotTests/EdgeLabelExamples.swift) and [the three collision examples](../Tests/GraphDiagramSnapshotTests/CollisionExamples.swift).
