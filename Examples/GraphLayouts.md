# Choosing a graph layout

A [graph diagram](GraphDiagrams.md) can show the same connections in several ways. Choose the arrangement that answers the reader’s question. The [SwiftUI gallery](../Tests/GraphDiagramSnapshotTests/SpecializedExamples.swift) contains the complete examples below.

| Question | Layout |
| --- | --- |
| Which branch owns each item? | `.tree(root:)` |
| How many hops from a starting point? | `.radial(root:)` |
| Which vertices have the most connections? | `.concentric()` |
| Which groups are closely connected? | `.forceDirected()` |
| Which pairs match across two sets? | `.bipartite()` |
| Who owns each step? | `.swimlane(by:)` |
| When do events occur together? | `.timeline(by:)` |

## Follow a hierarchy

A tree centers each parent between its first and last child. A wide label in one branch leaves room for its neighbors. The root can be any vertex, even one whose edges all point toward it.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct Bakery: View {
    let menu = InlineGraph(edges: [
        ("Pastries", "Laminated"), ("Pastries", "Choux"),
        ("Laminated", "Croissant"), ("Laminated", "Danish"), ("Laminated", "Palmier"),
        ("Choux", "Éclair"), ("Choux", "Paris-Brest"),
    ])

    var body: some View {
        GraphDiagram(menu, layout: .tree(root: "Pastries").edgeRouting(.curved).siblingSpacing(14))
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.pastryTree.png" width="581" alt="Five pastries grouped under two doughs, with each dough centered over its own branch">

Use `.tree(root: "Archive", axis: .horizontal).ordered(by: <)` to read folders from left to right with siblings in alphabetical order.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.fileOutline.png" width="448" alt="The archive branches into two folders with their files on the right">

Both tree and radial layouts use breadth-first traversal in either direction. On a cycle or at a join, the first discovery chooses the parent. The diagram still draws every original edge with its original direction. An absent root falls back to the first vertex in the requested order. A tree places disconnected components side by side.

## Choose what distance from the center means

With `.radial(root: "Base")`, one ring represents one hop. The field teams all reach the base in two hops. Disconnected components use additional rings beyond the reachable vertices.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.radioHops.png" width="351" alt="A base station surrounded by three relays and six teams on an outer ring">

With `.concentric()`, each ring groups vertices of equal degree. A unique vertex of highest degree occupies the center. A loop contributes two to the degree. Here three services share the inner ring, while each database has one connection.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.serviceTiers.png" width="381" alt="An API at the center, three services on the next ring and three databases on the outside">

In both layouts, `.spacing(24)` sets the gap between rings and `.siblingSpacing(12)` sets the gap between neighbors on a ring. `.startAngle(.degrees(90))` starts each ring at the bottom. `.clockwise(false)` reverses its order. A radius sets a minimum for the first ring outside the center. The layout expands the rings to fit measured labels.

## Find groups in a small network

A force-directed layout pulls connected vertices together and pushes all pairs apart. Here one collaboration joins the two groups. The app highlights that edge by reading its endpoints from the undirected view.

```swift
struct Coauthors: View {
    let papers = InlineGraph(edges: [
        ("Mira", "Sam"), ("Sam", "Ana"), ("Ana", "Mira"),
        ("Mira", "Jan"), ("Jan", "Eli"), ("Eli", "Ivo"), ("Ivo", "Jan"),
    ])

    var body: some View {
        let network = papers.indexingIncomingEdges().undirected()
        GraphDiagram(network, layout: .forceDirected().spacing(20))
            .edgeTint { edge in
                network.source(of: edge) == "Mira" && network.destination(of: edge) == "Jan" ? .orange : nil
            }
            .graphDiagramStyle(.network)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.researchNetwork.png" width="402" alt="Two triangles of coauthors joined by an orange connection between Mira and Jan">

Placement starts from a spiral in vertex order. The same ordered inputs, sizes and settings give the same result. Each pass examines every pair of vertices and each edge. The default is 60 passes, with a limit of 200. A final sweep separates overlapping labels. Edge crossings can remain.

An isolated vertex still appears. Pia has no climbing partner yet.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.climbingPartners.png" width="450" alt="Climbing partners in mint with Pia shown separately in yellow">

## Compare two sets

A bipartite layout alternates sides with each hop. The first ordered vertex of each component starts on the first side. Use `.ordered(by:)` to put the same category first across disconnected components. On an odd cycle, some edges will remain on the same side.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.tutoring.png" width="400" alt="Three tutors in the left column matched to four subjects on the right">

Switch to `.bipartite(axis: .vertical).spacing(horizontal: 20, vertical: 76)` for two rows. Here the first row names growers and the second names their produce.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.farmSuppliers.png" width="455" alt="Growers above the fruit each supplies to a market stall">

## Keep each team in its own lane

Use a key from the app to place related steps in one row. Lanes follow the order in which keys first appear. The graph determines the stages. Two concurrent tasks sharing a lane get successive slots within that stage.

```swift
struct Studio: View {
    let edit = InlineGraph(edges: [
        ("Shoot", "Cut"), ("Cut", "Grade"), ("Grade", "Export"),
        ("Record", "Clean"), ("Clean", "Mix"), ("Mix", "Export"),
    ])
    let picture = ["Shoot", "Cut", "Grade", "Export"]

    var body: some View {
        let lanes = GraphDiagramLayout<String>.swimlane { picture.contains($0) }
            .spacing(horizontal: 40, vertical: 44)
        GraphDiagram(edit, layout: lanes.edgeRouting(.curved))
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.studioLanes.png" width="578" alt="Picture and sound progress in parallel rows and join at Export">

## Align simultaneous events

A timeline sorts distinct keys into consecutive columns. Events with equal keys share a column. This shows order and simultaneity. Column gaps stay the same regardless of elapsed time. Here the app stores minutes since midnight in a caller-owned property map.

```swift
struct Departure: View {
    let tasks = InlineGraph(edges: [
        ("Check-in", "Gate open"), ("Gate open", "Boarding"), ("Boarding", "Depart"),
        ("Check-in", "Load bags"), ("Load bags", "Hold shut"), ("Hold shut", "Depart"),
    ])
    let minutes = DictionaryPropertyMap([
        "Check-in": 360, "Gate open": 420, "Load bags": 420,
        "Boarding": 430, "Hold shut": 430, "Depart": 450,
    ], defaultValue: 0)

    var body: some View {
        GraphDiagram(tasks, layout: .timeline { minutes[$0] }.edgeRouting(.curved))
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.flightTimeline.png" width="547" alt="Flight preparations grouped by time, with two events at seven and two at ten past seven">

## Untangle a layered diagram

Four flights arrive in time order, but alternating flights use different belts. A forward sweep can move the two belts. A reverse sweep can group flights by belt, removing the remaining crossing.

```swift
struct BaggageReclaim: View {
    let flights = InlineGraph(edges: [
        ("Lisbon", "Belt 4"), ("Vienna", "Belt 8"),
        ("Porto", "Belt 4"), ("Prague", "Belt 8"),
    ])

    var body: some View {
        GraphDiagram(flights, layout: .layered().minimizeCrossings())
            .edgeTint { $0.destination == "Belt 4" ? .indigo : .orange }
            .graphVertexStyle(.capsule)
            .graphEdgeStyle(.curvedArrow)
    }
}
```

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.baggageBelts.png" width="455" alt="The reverse sweep puts Lisbon and Porto next to one another and removes a crossing">

The default budget is four sweeps. Use `.minimizeCrossings(passes: 1)` to try just the forward sweep, or pass a larger budget for dense diagrams. The layout scores the original order and each candidate by counting crossings between adjacent layers. It keeps the earliest arrangement with the lowest score. The result respects `.ordered(by:)` and can still contain crossings. Long bypass routes are excluded from the score.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.buildAgents.png" width="406" alt="Mobile and desktop builds grouped vertically by build host and signing key">

[See both examples](../Tests/GraphDiagramSnapshotTests/CrossingExamples.swift).
