# Solve a graph problem

Pick a question, run the example from the repository root and adapt its data to your app.

## Compare the fewest rides, fastest train and lowest fare

Run `swift run TrainCosts` with default traits. The direct train takes 45 minutes. Change at Junction to save 20 minutes or at Harbor to save $4. Pass a key path to `shortestPath` to choose which cost to minimize.

@Snippet(path: "Graphs/Snippets/TrainCosts")

When Junction closes for the weekend, `filterVertices` creates a view that excludes the station. The observer prints Center, Harbor and Airport as Dijkstra examines them. The 45-minute direct train wins. The original timetable still includes Junction.

If you only display a number, use `unweightedDistance(from:to:)` for steps or `shortestDistance(from:to:weight:)` for costs. For many destinations from one station, save `shortestPaths(from:using:)` and reconstruct each route with `path(to:in:)`. For many origins and destinations on a fixed network with incoming edges, prepare `contractionHierarchy(weight:)` once.

## Find a route on a grid

Run `swift run --traits GridGraph,Pathfinding GridRoute`. Walk from S to E, avoiding walls marked with `#`. The two corners are nine steps apart on an empty grid. The walls force a detour that takes the total to 13.

@Snippet(path: "Graphs/Snippets/GridRoute")

Manhattan distance ignores walls, so it remains a lower bound when you block cells with `GridGraph.cells(in:)`. Allowing unit-cost diagonal moves breaks this guarantee. A diagonal can cover two units of Manhattan distance in one step.

## Solve a word ladder

Run `swift run WordLadder`. Each move changes one letter and must give another word in the list. All the words here have four letters. The neighbor function compares them one character at a time.

@Snippet(path: "Graphs/Snippets/WordLadder")

The search asks for neighbors as it visits words. Try adding `"worm"` and `"word"` to give the search another way to reach `"warm"`.

## Work out what to rebuild

Run `swift run ModuleDependencies`. Each edge points from a module to its dependency. To find the clients of a changed module, reverse the edges and follow them from the change. The result includes the changed module itself.

@Snippet(path: "Graphs/Snippets/ModuleDependencies")

## Draw a dependency diagram

Run `swift run DrawDependencies > modules.svg` and open the file in a browser. The drawing puts each module below the modules that use it. A red line marks an import that closes a cycle. See <doc:AlgorithmsCatalog#Layered-Drawing> for the picture.

In SwiftUI, add the `GraphsUI` product to your target and use `GraphDiagram`. It measures the vertices, arranges them and draws the lines. Here the styles depend on the selected module:

@Snippet(path: "Graphs/Snippets/DrawInSwiftUI")

![Eight modules as cards in columns, from App on the left to Core on the right. Player, Images, Storage and Core are orange, and so are the lines between them.](swiftui-diagram)

Run `swift run DrawInSwiftUI modules.png` on a Mac to save this picture.

- **Labels:** Pass closures for vertices and edges, such as `Text("\(roads[road]) min")`.
- **Vertices:** Use `.bordered`, `.filled`, `.circle` or `.plain`, or write a `GraphVertexStyle`.
- **Edges:** Pass a color, a stroke, a route and an arrowhead to `.line(…)`, or write a `GraphEdgeStyle`.
- **Structure:** Use `.layered(…)`, `.circular()` or `.fixed([…])`, or write a `GraphDiagramStyle`.
- **Actions:** `vertexAction { … }` and `edgeAction { … }` turn vertices and lines into buttons. Your own styles can call the actions from any gesture.
- **Around the diagram:** `graphBackground` and `graphOverlay` tell you where vertices and layers are, for a box around a group or a note next to a module.

A diagram style receives the vertices and edges as views. This one shows a column for each team, with lines between the columns:

```swift
struct TeamStyle: GraphDiagramStyle {
    var teams: [[String]]

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 60) {
            ForEach(teams, id: \.self) { team in
                VStack(spacing: 20) {
                    configuration.vertices.filter { team.map(AnyHashable.init).contains($0.id) }
                }
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .graphOverlay { _ in configuration.edges }
    }
}
```

If a formula decides the positions, write a `GraphLayout` and pass it to `.arranged(by:)`.

## Schedule independent tasks together

Run `swift run BuildOrder` with Connectivity, enabled by default. Each pair points from a prerequisite to a module that needs it. If you already store imports in the opposite direction, use `reversed()` as shown above. Build the batches in sequence. Within one batch, modules can build concurrently.

@Snippet(path: "Graphs/Snippets/BuildOrder")

The output is `Core`, then `UI + Network`, then `App`. The same topological order also gives you a simpler dependency diagram. The reduced view hides Core → App because App already waits for Core through UI and Network. Use the same unchanged graph for both operations.

Add `("App", "Core")` to see the cycle report. The reduction then returns `nil`. If you only need the batches and a cycle report, call `build.topologicalSort(using: .kahn()).generationsResult(in: build)` directly.

When a single worker builds the modules, try `build.topologicalSort(using: .kahn().prioritizing(by: <))`. The worker chooses the alphabetically first ready module after each completion. Network now precedes UI. The two still belong to the same parallel batch.

## Decide who can pair up

Run `swift run --traits Optimization MatchFriends`. Any two friends joined by an edge can be paired. Pairing Ana with Bo first would leave both Cam and Dee without partners. A maximum matching can rearrange that choice.

@Snippet(path: "Graphs/Snippets/MatchFriends")

## Assign people to shifts

Run `swift run --traits BipartiteGraph,Optimization StaffShifts`. Put workers on the left and shifts on the right. Ada can work either shift. Ben can only work mornings. Hopcroft–Karp fills both shifts by giving Ben the morning and Ada the evening.

@Snippet(path: "Graphs/Snippets/StaffShifts")

Call `bipartiteView()` to check an existing graph. When each pair has a cost, use `.hungarian().minimizing(cost)`. For preference scores, use `.hungarian().maximizing(score)`. Both fill as many shifts as possible before comparing totals.

## Check whether links must cross

Run `swift run --traits GraphFamilies UtilityGraph`. Three houses each need a connection to each of three utilities. The graph has six vertices and nine edges. Testing planarity shows that a crossing is unavoidable.

@Snippet(path: "Graphs/Snippets/UtilityGraph")

When the answer is yes to `isPlanar()`, ask for a planar embedding before computing a drawing. The planarity check uses the simple undirected form of the graph.

## Adjust the solution

- <doc:ChoosingGraphType> covers stable IDs, implicit neighbors, grids and storage choices.
- <doc:GraphConcepts> explains why a return trip may be impossible even on a connected graph.
- <doc:AlgorithmsCatalog> compares strategies, costs and constraints.
- <doc:ObservingAlgorithms> shows which vertices a query examines.
- <doc:AddingAnAlgorithm> covers the steps for a new strategy.
