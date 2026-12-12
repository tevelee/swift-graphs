# Explore the graph APIs

Run these two programs from the repository root with the Full trait. Each program uses the public Graphs module.

## Explore a road network

Run `swift run --traits Full CityNetwork`. The graph stores one-way routes with distances in miles. The route with the fewest stops goes through Vegas. The shortest route goes through San Diego and saves 15 miles.

The same roads support several questions. Use a reversed view to find cities with a route into Denver, an undirected view to identify bridges, and a separate capacity for each road to model freight traffic.

@Snippet(path: "Graphs/Snippets/CityNetwork")

## Generate, combine and save graphs

Run `swift run --traits Full GraphModels`. Combine two paths to make a grid, compare tours on a ring, and match vertices across two partitions. The last example writes city names and road distances to JSON and reads them into a new adjacency list.

@Snippet(path: "Graphs/Snippets/GraphModels")
