# Run the examples

Open `Examples/Package.swift` in Xcode and choose an executable scheme, or use Swift 6.2 or newer to run the commands below from the repository root. All four apps use the local checkout and include a built-in example.

| App | Problem | Graph APIs |
| --- | --- | --- |
| [DiagramStudio](#explore-diagrams-on-macos) | Design and edit an interactive graph | `GraphsSwiftUI`, `GraphDiagram`, `GraphEditHistory` |
| [TrailMap](#find-a-walk-around-blocked-cells) | Walk around walls | `GridGraph.cells`, `shortestPath` |
| [ShiftPlanner](#assign-shifts-at-the-lowest-total-cost) | Match workers to shifts | `bipartiteView`, `.hungarian(minimizing:)` |
| [LANParty](#solve-lan-party) | Solve Advent of Code 2024, Day 23 | `InlineGraph`, `cliques`, `maximumCliques` |

The package enables the GridGraph, Optimization and Advanced traits. LANParty also uses [Swift Algorithms](https://github.com/apple/swift-algorithms) to enumerate combinations.

## Explore diagrams on macOS

Run **DiagramStudio** on macOS 13 or later. In Xcode, choose the DiagramStudio scheme and My Mac. From the repository root, run

```sh
swift run --package-path Examples DiagramStudio
```

Drag **Design** in the opening graph. The incoming and outgoing arrows follow it as you move. The inspector lets you change the routing, appearance and layout while keeping your graph.

![Dragging Design between Brief and Review](DiagramStudio.gif)

- **Move and align.** Drag vertices, pin a selected vertex, or enable snapping and alignment guides. Reset positions clears all manual offsets. Drag empty space to pan and use Fit to bring everything back into view.
- **Edit connections.** Turn on Connect and drag a dot to another vertex. Click an edge and drag either ring to reconnect it. Select a vertex or edge and click the trash button to delete it. The editor accepts one edge per ordered pair of distinct vertices.
- **Experiment.** Use the Publishing menu to load another graph or start with a blank canvas. Add vertices with the + Vertex button. Undo and redo cover edits and loading a sample. Changes stay in memory while the window is open.
- **Explore the gallery.** Search the sidebar for Voice memo, Freight transfer or Live mix. Try Resume and Pause, expand a port, or reroute the vocals. Reset example restores the starting state. Return to Playground to resume editing your own graph.

The [playground](Sources/DiagramStudio/Playground.swift) binds offsets to its edit history. A smaller view can store them directly in SwiftUI state.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct DraggableWorkflow: View {
    @State private var offsets: [String: CGSize] = [:]
    let jobs = InlineGraph(edges: [("Brief", "Design"), ("Design", "Review")])

    var body: some View {
        GraphDiagram(jobs)
            .vertexOffsets($offsets)
            .graphEdgeRouting(.curved)
            .padding(80)
    }
}
```

The [gallery](Sources/DiagramGallery) and [snapshot tests](../Tests/GraphDiagramSnapshotTests/DiagramSnapshots.swift) share the same views. Each example uses the public API. The [diagram guide](GraphDiagrams.md) links to the individual techniques.

## Find a walk around blocked cells

[TrailMap](Sources/TrailMap/TrailMap.swift) accepts one argument per row. Use `S` for the start, `E` for the exit, `.` for open ground and `#` for a wall. Movement is horizontal or vertical. The grid excludes walls and missing cells in shorter rows. The route with the fewest steps is marked with stars.

```sh
swift run --package-path Examples TrailMap 'S#E' '...'
```

```text
S#E
***
4 steps
```

Try replacing the second row with `'.#.'` to block the return path. Omit the arguments to solve the larger built-in map.

## Assign shifts at the lowest total cost

[ShiftPlanner](Sources/ShiftPlanner/ShiftPlanner.swift) gives each person at most one shift. The program first fills as many shifts as it can, then minimizes the sum of preference costs. Both workers prefer mornings. Giving Ben the morning saves more than giving it to Ada.

```sh
swift run --package-path Examples ShiftPlanner
```

```text
Morning — Ben
Evening — Ada
Total cost 3
```

Pass absent workers by name with `swift run --package-path Examples ShiftPlanner Ben`. The planner will leave a shift unfilled. Edit the offers in the source to change costs or omit a pairing.

## Solve LAN Party

[LANParty](Sources/LANParty/LANParty.swift) solves both parts of [Advent of Code 2024, Day 23](https://adventofcode.com/2024/day/23). Each line such as `ta-ax` links two computers in both directions. The built-in network has five computers.

```mermaid
graph LR
    dw --- ta
    dw --- ax
    ta --- ax
    ta --- by
    ta --- cz
    ax --- by
    ax --- cz
    by --- cz
    classDef party fill:#ccfbf1,stroke:#0d9488,color:#134e4a
    class ta,ax,by,cz party
```

```sh
swift run --package-path Examples LANParty
```

```text
Part 1: 4
Part 2: ax,by,cz,ta
```

One clique search supplies both answers. `cliques()` uses Bron–Kerbosch and treats each connection as undirected.

```swift
let network = InlineGraph(edges: links)
let groups = network.cliques()
```

**Part 1** counts triangles with at least one computer whose name starts with `t`. A *maximal* clique is a group you can’t extend. The four highlighted computers form one maximal clique, but they contain three qualifying triangles. The fourth triangle is `ta,ax,dw`. The app takes triples from each maximal clique and deduplicates them because cliques can overlap.

**Part 2** needs a *maximum* clique, the largest fully connected group. Sort its names and join them with commas. If several groups tie, the app picks the alphabetically first password.

To try your own input, pass a file path or use `-` to read standard input.

```sh
swift run --package-path Examples LANParty input.txt
swift run --package-path Examples LANParty - < input.txt
```

## Check the results

```sh
swift test --package-path Examples -Xswiftc -warnings-as-errors
```
