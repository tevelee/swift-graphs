# Graph diagrams in SwiftUI

Add the `Graphs` and `GraphsSwiftUI` library products to the app target. `GraphDiagram` uses SwiftUI’s Layout API and runs on iOS 16, Mac Catalyst 16, macOS 13, tvOS 16, watchOS 9 and visionOS 1 or newer. No package trait is required.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct BuildPipeline: View {
    let jobs = InlineGraph(edges: [("Build", "Test"), ("Test", "Deploy")])

    var body: some View {
        GraphDiagram(jobs)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.pipeline.png" width="346" alt="Build points to Test, which points to Deploy">

The diagram reads a finite graph that conforms to `VertexListGraph`, `EdgeListGraph` and `IncidenceGraph`. Vertex descriptors must be hashable. Isolated vertices still appear. The edge list supplies one view for each occurrence, including repeated equal values. On an `UndirectedIncidenceGraph` exposing both incidences, the default style omits arrowheads.

Try the [interactive macOS app](README.md#explore-diagrams-on-macos) with `swift run --package-path Examples DiagramStudio`. Drag a vertex, switch layouts or browse the examples below as live SwiftUI views.

## Examples by task

| To do this | Start here |
| --- | --- |
| Draw start and end symbols from a state property | [State machines](GraphStateMachines.md) |
| Place a tree, radial network, timeline or swimlane | [Specialized layouts](GraphLayouts.md) |
| Add markers, dividers and callouts outside the vertices | [Annotations](GraphAnnotations.md) |
| Lay out nested groups or expand a subsystem | [Clusters](GraphClusters.md) |
| Place captions along a route and avoid overlaps | [Edge labels](GraphEdgeLabels.md) |
| Highlight a route or color connected components | [Highlights and property maps](GraphHighlights.md) |
| Tap, drag, select, connect, pan and zoom | [Interaction and geometry](GraphInteraction.md) |
| Snap, reconnect and undo graph edits | [Editing](GraphEditing.md) |
| Animate insertions, removals and layout changes | [Transitions](GraphTransitions.md) |

## Choose an appearance

Start with `GraphDiagram(graph)`. Change the appearance with one modifier on the diagram or its container. The same selection binding works with every style.

| `.graphDiagramStyle(…)` | Use it for |
| --- | --- |
| `.automatic` | Rounded, bordered labels. Restores the default inside a styled container. |
| `.compact` | Small capsules for a pipeline or a dense status display. |
| `.flowchart` | Workflow cards joined at right angles. |
| `.network` | Circular vertices that grow to enclose a name, initials or an icon. |
| `.plain` | Your own controls or labels. A selected vertex gains an underline. |

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.styleComparison.png" width="451" alt="The same import workflow in automatic, compact, flowchart and plain styles">

```swift
struct Exchanges: View {
    @State private var selected: String? = "BER"
    let fibers = InlineGraph(edges: [
        ("AMS", "HAM"), ("HAM", "BER"), ("BER", "PRG"), ("PRG", "VIE"),
        ("VIE", "FRA"), ("FRA", "AMS"), ("AMS", "BER"), ("BER", "FRA"),
    ])

    var body: some View {
        let network = fibers.indexingIncomingEdges().undirected()
        GraphDiagram(network, layout: .circular(spacing: 32), selection: $selected)
            .graphDiagramStyle(.network)
            .tint(.cyan)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.network.png" width="270" alt="Six exchanges in a circle with Berlin selected">

Choose the route separately with `.graphEdgeRouting(.direct)`, `.graphEdgeRouting(.curved)` or `.graphEdgeRouting(.orthogonal)`. Adjacent layers guide the direction of bends. Loops, parallel edges and connections that skip layers keep their separate routes.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.services.png" width="367" alt="A compact service diagram with smooth curves and a slow connection highlighted in orange">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.dispatch.png" width="331" alt="A flowchart of three ways to dispatch a parcel">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.tournament.png" width="344" alt="A tournament bracket using plain labels with orthogonal connections">

[See the complete examples](Sources/DiagramGallery/BuiltInStyles.swift).

### Combine vertex and edge styles

Use `.graphVertexStyle` and `.graphEdgeStyle` to replace one part of a diagram style. For example, show a proposed bus route with dashed lines and compact labels. The route runs from right to left while the text stays upright.

```swift
struct NightBus: View {
    let route = InlineGraph(edges: [("Depot", "Museum"), ("Museum", "Quay"), ("Quay", "Station")])

    var body: some View {
        GraphDiagram(route, layout: .layered().reversed().spacing(horizontal: 56, vertical: 18))
            .vertexTint { $0 == "Station" ? .orange : .mint }
            .edgeTint { _ in .mint }
            .graphVertexStyle(.capsule)
            .graphEdgeStyle(.dashed)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.nightBus.png" width="448" alt="A proposed night shuttle with dashed links between stops">

Use `.circle` with `.curvedArrow` to draw a branching circuit. Any `GraphDiagramStyle` can supply either part. Implement just `GraphVertexStyle` or `GraphEdgeStyle` to share a single treatment across diagrams. An explicit component style takes precedence over the corresponding part of the diagram style. See the [two combinations](Sources/DiagramGallery/ComponentExamples.swift).

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.accessTree.png" width="322" alt="Curved connections from two controllers to their respective doors">

### Attach connections to ports

Use `.connections(from: .trailing, to: .leading)` on a layout to attach all edges to fixed points. To name ports, define unit points that match your label. A mixing desk has two equally tall rows, so their centers are a quarter and three quarters of the way down its trailing side.

```swift
private extension UnitPoint {
    static let cue = UnitPoint(x: 1, y: 0.25)
    static let master = UnitPoint(x: 1, y: 0.75)
}

struct Mixer: View {
    let feeds = InlineGraph(edges: [("Desk", "Headphones"), ("Desk", "Speakers")])

    var body: some View {
        GraphDiagram(feeds, layout: .layered(spacing: 112, siblingSpacing: 42)) { device in
            if device == "Desk" {
                VStack(spacing: 0) {
                    Text("Cue").frame(height: 32)
                    Text("Master").frame(height: 32)
                }
            } else {
                Text(device)
            }
        }
        .edgePorts { edge in
            GraphEdgePorts(from: edge.destination == "Headphones" ? .cue : .master, to: .leading)
        }
        .graphBackground { _ in GraphGrid(.dots) }
        .graphDiagramStyle(.plain)
        .graphEdgeStyle(.curvedArrow)
        .graphArrowhead(.open, size: 10, inset: 5)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.mixingConsole.png" width="404" alt="Two audio outputs connected independently to headphones and speakers">

A port is relative to the measured vertex frame, starting at its top leading corner. Return `nil` for an edge to use the layout’s ports. Leave a point unspecified to route to the vertex outline. Use `GraphGrid(.lines)` for graph paper or `GraphGrid(.dots)` for a lighter guide.

For UML inheritance, use `.graphArrowhead(.hollowTriangle)` on an edge from the subclass to the superclass. For aggregation, use `.graphArrowhead(.hollowDiamond)` from the part to the whole.

Use `.graphArrowhead(.hollowCircle)` for an interface a component provides and `.graphArrowhead(.halfCircle)` for one it requires. The semicircular socket opens toward the destination. All four outlines let the background show through. The `.open` arrow has two strokes and no base.

Other choices are `.filled`, `.chevron`, `.diamond`, `.circle` and `.none`. The inset leaves a gap before the destination. Short edges scale the arrow down. Hiding a tip preserves `configuration.isDirected`. See the [mixer, trail and legend examples](Sources/DiagramGallery/PortExamples.swift).

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.arrowLegend.png" width="446" alt="Ten endpoint styles, including a circle and a semicircular socket for components that provide and require the Query API">

### Draw a custom arrowhead

Define your own static constant to use the same dot syntax as the built-in shapes. Diagram Studio adds a bar that crosses the line at its endpoint.

```swift
extension GraphArrowhead {
    static let bar = GraphArrowhead(shaftEnd: 0.5) { rect in
        Path(rect.insetBy(dx: rect.width * 0.4, dy: 0))
    }
}

// Apply to a diagram.
diagram.graphArrowhead(.bar, size: 12, inset: 3)
```

Draw toward the right in the supplied square. The diagram fills the path with the edge color and rotates it to follow the incoming line. The square shrinks on short edges. By default the line stops at the left edge of the square. Set `shaftEnd` to `0.5` to meet the center of the bar, or `1` to reach the tip.

## Choose a layout

With `.automatic`, the default, a single cycle of three or more vertices follows its edges around a circle. An undirected path follows its connections in one row, starting with the first endpoint in the vertex list. A hub with at least five spokes sits at the center. A graph with no edges uses a grid. Other graphs use layers. Set the layout explicitly when editing a graph if you want to keep the same arrangement as connections change.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.trainLine.png" width="462" alt="Four stations on a line, even with edges stored in different directions">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.rotation.png" width="292" alt="Equipment checks arranged in cycle order">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.hub.png" width="332" alt="Router at the center of six devices">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.library.png" width="317" alt="Nine standalone courses in a grid">

| Layout | When to use it |
| --- | --- |
| `.layered()` | A build pipeline or dependency graph. Each step in a directed acyclic graph advances at least one layer. |
| `.layered(axis: .vertical, spacing: 40, siblingSpacing: 24)` | A hierarchy. Adjust the space between layers separately from the space between siblings. |
| `.circular(spacing: 42)` | A rotation. The first listed vertex sits at the top and the rest follow clockwise. |
| `.circular(center: "Router")` | One hub with a ring of neighbors. An absent center leaves all vertices on the ring. |
| `.grid(columns: 3, spacing: 34)` | A floor plan. Rows follow vertex list order and the largest label determines each column width. |
| `.positioned { stops[$0] }` | A schematic with known positions. Supply each center in points. The diagram translates all centers together to fit the result. |

SwiftUI measures the styled vertices at their ideal size. Use `ScrollView([.horizontal, .vertical])` around a large diagram. Long edges that skip layers bend away from the row. Use `.minimizeCrossings()` to try alternating forward and backward sweeps in a layered layout. An explicit sibling order takes priority. Dense diagrams can still have crossings. Use [`.edgeLabelPosition()`](GraphEdgeLabels.md) to reserve space for captions, add padding for overlays or supply coordinates to control a dense arrangement.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.dependencies.png" width="410" alt="The App imports Search and Core, while Search also imports Core">

### Compose a layout

Start with a layout and adjust it with modifiers. Each modifier returns a copy. You can reuse the same layout in another diagram with a different alignment or more room for labels.

```swift
struct PhotoReview: View {
    let jobs = InlineGraph(edges: [("Review", "Edit"), ("Review", "Publish")])
    let workflow = GraphDiagramLayout<String>.layered(axis: .vertical)
        .ordered(by: <)
        .spacing(46)
        .siblingSpacing(14)
        .edgeRouting(.curved)

    var body: some View {
        GraphDiagram(jobs, layout: workflow.alignment(.leading))
            .graphDiagramStyle(.compact)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.rowAlignment.png" width="463" alt="The Review step aligned to the leading edge, middle and trailing edge of the row below it">

The last modifier for each setting wins, including over a value passed to the factory.

| Modifier | Effect |
| --- | --- |
| `.alignment(.leading)` | Aligns rows in a vertical diagram. Use `.top` for columns in a horizontal diagram. A corner such as `.topLeading` also aligns unequal labels within each layer. Accepts any SwiftUI `UnitPoint`. |
| `.ordered(by: <)` | Sorts siblings within each layer. Ties keep their previous order. A comparator can look up priorities or other properties by vertex descriptor. |
| `.spacing(46)` | Sets the gap between layers, grid cells or adjacent views around a ring. |
| `.siblingSpacing(14)` | Sets the gap within each layer. On a grid this overrides the column gap and leaves the row gap alone. |
| `.edgeRouting(.curved)` | Overrides the style’s routing. A view’s `.graphEdgeRouting(…)` takes precedence over both. |

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.triage.png" width="483" alt="Support tickets ordered by priority, keeping the urgent route at the top">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.spacingComparison.png" width="410" alt="Two document intake diagrams with compact gaps and wider gaps for labels">

Grids align each label within its cell and fill in sorted order. Rings sort around the center, leaving the hub in place. When `.automatic` follows a path or cycle, ordering chooses the starting endpoint or vertex and breaks ties between neighbors. The layout still follows the connections. A `.positioned` layout keeps your exact coordinates.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.menu.png" width="344" alt="Café menu sorted alphabetically with leading-aligned grid cells">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.radio.png" width="279" alt="Radio channels in numerical order around headquarters">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.hebrew.png" width="265" alt="Hebrew pickup options with the first step aligned to the right">

[See the composed layout examples](Sources/DiagramGallery/ComposedLayouts.swift).

The circular layout accepts a starting angle, direction and radius. The trail below begins at the right and proceeds counterclockwise with `.circular().startAngle(.degrees(0)).clockwise(false).radius(122)`. Leave out the radius to size the circle from the measured labels.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.trailPlan.png" width="358" alt="Five trail stops around a center label showing total distance">

### Use measured label sizes

For a fixed map, `.positioned` needs only a vertex descriptor. For an arrangement that depends on the styled labels, use `.custom`. Its closure receives the vertices paired with their sizes and a list of source and destination pairs. It returns one center per vertex, in order. Vertex descriptors must be `Sendable` for this layout because SwiftUI can measure off the main thread.

```swift
let steps = GraphDiagramLayout<String>.custom { vertices, _ in
    var cursor = CGPoint.zero
    return vertices.map { item in
        defer {
            cursor.x += item.size.width + 20
            cursor.y += item.size.height + 8
        }
        return CGPoint(x: cursor.x + item.size.width / 2, y: cursor.y)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.customLayout.png" width="425" alt="Overnight jobs with a staircase layout">
<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.floorPlan.png" width="420" alt="A directed gallery walk through nine rooms on a grid">

[See the complete layout examples](Sources/DiagramGallery/LayoutExamples.swift).

To make a reusable layout respond to modifiers, accept a third argument in `.custom`. The vertices arrive in the requested order, paired with their measured sizes. The edge list retains graph order. Choose defaults for any gaps the caller leaves unspecified.

```swift
extension GraphDiagramLayout where Vertex: Sendable {
    static var schedule: Self {
        .custom { vertices, _, configuration in
            var y: CGFloat = 0
            return vertices.map { item in
                defer { y += item.size.height + (configuration.spacing ?? 20) }
                let x = (0.5 - configuration.alignment.x) * item.size.width
                return CGPoint(x: x, y: y + item.size.height / 2)
            }
        }
    }
}

let recordingDay = GraphDiagramLayout<String>.schedule
    .alignment(.trailing)
    .ordered(by: <)
    .spacing(30)
    .edgeRouting(.orthogonal)
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.agenda.png" width="231" alt="A custom schedule layout ordered by recording time with trailing edges aligned">

For a layout that needs connectivity, initialize `GraphDiagramLayout` with a closure taking the vertices, indexed connections, direction flag and layout options. Return a `GraphDiagramPlacement` that maps measured sizes to centers in input order. The diagram can measure this placement repeatedly without rebuilding the topology. Use `prepare` to reuse another layout with its own options, or `build` to forward the current options. The [public layout examples](../Tests/GraphsSwiftUITests/PublicLayoutTests.swift) show both stages.

## Bind a selection

A binding turns each vertex into a plain button. Pressing the selected vertex clears the binding. Omit the binding when supplying your own controls.

```swift
struct Rotation: View {
    @State private var selected: String? = "Mira"
    let shifts = InlineGraph(edges: [
        ("Mira", "Luis"), ("Luis", "Ada"), ("Ada", "Jules"),
        ("Jules", "Eli"), ("Eli", "Mia"), ("Mia", "Mira"),
    ])

    var body: some View {
        GraphDiagram(shifts, layout: .circular(spacing: 42), selection: $selected) { name in
            Text(name).bold()
        }
        .tint(.mint)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.incidentResponse.png" width="370" alt="Six engineers in a weekly on-call rotation with Mira selected">

## Read properties in the builders

Supply only the builder you need. A single trailing closure labels vertices. To keep the default station names and add travel times, pass `edge:` explicitly.

```swift
let trip = WeightedGraph<String, UInt> {
    ("Terminal 1", "Car rental", 6)
    ("Car rental", "Terminal 2", 4)
}
let shuttle = GraphDiagram(trip, edge: { Text("\(trip[$0]) min") })
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.airport.png" width="465" alt="Shuttle stops with travel times between them">

Each builder receives the corresponding descriptor. Here the edge descriptor retrieves a fare, even when three trains share the same endpoints.

```swift
struct Departures: View {
    let services: KeyedGraph<String, NoValue, String>

    var body: some View {
        GraphDiagram(services, layout: .layered(spacing: 190)) { station in
            Text(station).bold()
        } edge: { service in
            Text(services[service])
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(.background, in: Capsule())
        }
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.trainFares.png" width="405" alt="Three departures from Budapest to Vienna with independent prices">

## Highlight an algorithm result

Pass a path to `highlight` to tint its vertices and edges. A missing path leaves the diagram unchanged. Apply these modifiers directly to the diagram, before general SwiftUI modifiers such as `padding()`.

```swift
let routes = InlineGraph(edges: [
    ("Central", "North"), ("Central", "Lake"), ("North", "Stadium"),
    ("Lake", "Garden"), ("Garden", "Stadium"),
])
let best = routes.shortestPath(from: "Central", to: "Stadium")
let highlighted = GraphDiagram(routes)
    .highlight(best, tint: .mint)
    .dimUnhighlighted()
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.transfers.png" width="546" alt="The fewest transfers route through North highlighted in mint">

## Share a style

Implement `GraphDiagramStyle` and pass the style to `.graphDiagramStyle(_:)` on a diagram or any ancestor. A nearer style takes precedence. Override either method independently. Here the default arrows and edge labels remain in place.

```swift
struct BadgeStyle: GraphDiagramStyle {
    func makeVertex(configuration: VertexConfiguration) -> some View {
        configuration.label
            .padding(10)
            .background(configuration.resolvedTint.opacity(configuration.isSelected ? 0.3 : 0.1))
    }
}
```

Apply `.graphDiagramStyle(BadgeStyle())` to a stack of diagrams. A child can restore `.graphDiagramStyle(.automatic)`. This example switches between a style with dashed edges and the automatic style.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.delivery.png" width="424" alt="Two delivery diagrams showing inherited and overridden styles">

A style can read the vertex’s `degree`, `isSelected` and `resolvedTint`. A loop counts twice toward the degree. If the style draws a centered, convex shape, specify `vertexShape` to have diagonal lines meet its outline. Use `configuration.stroke` to keep the label and arrow while changing the line.

```swift
struct StationStyle: GraphDiagramStyle {
    var vertexShape: Capsule { Capsule() }

    func makeVertex(configuration: VertexConfiguration) -> some View {
        configuration.label
            .padding(10)
            .background(configuration.resolvedTint.opacity(configuration.isSelected ? 0.3 : 0.1), in: vertexShape)
    }

    func makeEdge(configuration: EdgeConfiguration) -> some View {
        let color = configuration.tint ?? (configuration.isIncidentToSelection ? Color.blue : .gray)
        configuration.stroke(color, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
    }
}
```

The edge configuration also reports `isDirected`, `isLoop` and the zero-based `parallelIndex` among `parallelCount` connections in either direction. A bidirectional timetable can give the outbound service and the return service different labels.

An edge body receives the whole diagram’s coordinate space. Stroke `configuration.shaft`, fill the optional `configuration.arrowhead` and position `configuration.label` at `configuration.labelPosition` after applying `.rotationEffect(configuration.labelAngle)`. The default shaft meets the center of the triangular arrowhead’s base. For a line without an arrow, use `configuration.path` or pass `showsArrowhead: false` to `configuration.stroke`. To draw a different route, use the measured `source` and `destination` frames. The [example styles](Sources/DiagramGallery/ExampleStyles.swift) use both approaches.

## Gallery

The [SwiftUI examples](Sources/DiagramGallery/GalleryDiagram.swift) render these images directly in the snapshot suite.

### Right-to-left order tracking

The diagram follows SwiftUI’s layout direction. In Arabic the first step appears on the right, with the arrows and shipping time aligned to the mirrored cards.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.fulfillment.png" width="544" alt="Order tracking from right to left with the shipping step selected">

### Release checks

The style reads the color scheme from the environment. The selected job highlights all incoming and outgoing edges.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.releases.png" width="650" alt="Parallel checks between compiling and packaging a release">

### Reporting lines

Orthogonal paths join the measured top and bottom edges of the employee views.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.organization.png" width="534" alt="Product team hierarchy with avatars, names and roles">

### Tram stops

Caller-supplied positions and circular markers show a branch at Market. The style draws each connection through the centers of its stops.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.tramStops.png" width="512" alt="Riverside line with a transfer from Market to the pier">

### Payment retries and two-way sync

A loop returns to the pending payment. Reciprocal edges carry different labels in each direction.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.retries.png" width="473" alt="Retry loop at Pending during payment processing">

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.sync.png" width="440" alt="Originals travel to the archive and thumbnails travel back">

### An isolated station and a branching approval workflow

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.powerGrid.png" width="572" alt="Undirected power lines with station C offline">

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.approval.png" width="317" alt="Travel approvals with large custom text arranged vertically">
