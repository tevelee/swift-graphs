# Solve a graph problem

Pick a question, run the example from the repository root and adapt its data to your app.

## Find the fewest stops or the fastest train

Run `swift run TrainCosts` with default traits. The direct train takes 45 minutes. Changing trains gets you there in 25. The two calls differ only in how they measure a route.

@Snippet(path: "Graphs/Snippets/TrainCosts")

If you only display a number, use `unweightedDistance(from:to:)` or `shortestDistance(from:to:using:)`. For many destinations from one station, save `shortestPaths(from:using:)` and reconstruct each route with `path(to:in:)`. For many origins and destinations on a fixed network with incoming edges, prepare `contractionHierarchy(weight:)` once. The strategy passed to `shortestPath` prepares the graph again for each query.

## Find a route on a grid

Run `swift run --traits GridGraph,Pathfinding GridRoute`. Each step costs one. Moving from one corner to the other takes nine horizontal steps and nine vertical steps.

@Snippet(path: "Graphs/Snippets/GridRoute")

Manhattan distance ignores walls, so it remains a lower bound when you block cells with `GridGraph.cells(in:)`. Allowing unit-cost diagonal moves breaks this guarantee. A diagonal can cover two units of Manhattan distance in one step.

## Work out what to rebuild

Run `swift run ModuleDependencies`. Each edge points from a module to its dependency. To find the clients of a changed module, reverse the edges and follow them from the change. The result includes the changed module itself.

@Snippet(path: "Graphs/Snippets/ModuleDependencies")

## Schedule independent tasks together

Run `swift run BuildOrder` with Connectivity, enabled by default. In the same dependency model, reverse the imports so that prerequisites come first. Build the batches in sequence. Within one batch, modules can build concurrently.

@Snippet(path: "Graphs/Snippets/BuildOrder")

The output is `Core`, then `UI + Network`, then `App`. Add an import from Core to App to exercise the cycle report. Use `topologicalSort()` when one valid serial order is enough.

## Decide who can pair up

Run `swift run --traits Optimization MatchFriends`. Any two friends joined by an edge can be paired. Pairing Ana with Bo first would leave both Cam and Dee without partners. A maximum matching can rearrange that choice.

@Snippet(path: "Graphs/Snippets/MatchFriends")

If the two sides have different roles, such as people and shifts, choose a bipartite graph. Call `bipartiteView()` to check an existing graph. Use `.hopcroftKarp()` to fill as many shifts as possible, or `.hungarian(minimizing:)` to minimize total cost among the largest assignments.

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
