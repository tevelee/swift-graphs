# Getting Started

Install Swift Graphs and create your first graph in minutes.

## Overview

This guide will walk you through installing Swift Graphs, creating your first graph, and running your first algorithm. By the end, you'll understand the basics of working with graphs in Swift.

## Installation

### Swift Package Manager

Add Swift Graphs to your `Package.swift` file:

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MyProject",
    dependencies: [
        .package(url: "https://github.com/tevelee/swift-graphs.git", from: "0.8.0")
    ],
    targets: [
        .target(
            name: "MyProject",
            dependencies: [
                .product(name: "Graphs", package: "swift-graphs")
            ]
        )
    ]
)
```

### Traits

With Swift 6.2 or later, only pathfinding and connectivity algorithms are included at first. Enable more with traits, or everything with `"Full"`:

```swift
.package(url: "https://github.com/tevelee/swift-graphs.git", from: "0.8.0", traits: ["Full"])
```

See <doc:Architecture> for the list of traits. Some examples in this documentation need more than the default ones.

### Xcode

1. Open your project in Xcode
2. Go to **File → Add Package Dependencies...**
3. Enter the repository URL: `https://github.com/tevelee/swift-graphs.git`
4. Select the version or branch
5. Click **Add Package**

## Your First Graph

Let's create a simple graph representing a social network:

```swift
import Graphs

// Step 1: Create a graph
var socialNetwork = AdjacencyList()

// Step 2: Add vertices (people)
let alice = socialNetwork.addVertex()
let bob = socialNetwork.addVertex()
let carol = socialNetwork.addVertex()
let dave = socialNetwork.addVertex()

// Step 3: Add edges (friendships)
socialNetwork.addEdge(from: alice, to: bob)
socialNetwork.addEdge(from: alice, to: carol)
socialNetwork.addEdge(from: bob, to: dave)
socialNetwork.addEdge(from: carol, to: dave)

print("Social network has \(socialNetwork.vertexCount) people")
print("and \(socialNetwork.edgeCount) friendships")
```

### Understanding the Code

1. **`AdjacencyList()`** - Creates a new graph using adjacency list representation (most common)
2. **`addVertex()`** - Adds a vertex and returns its descriptor
3. **`addEdge(from:to:)`** - Creates a connection between two vertices
4. **Descriptors** - Variables like `alice` are vertex descriptors, used to reference vertices

## Adding Properties

Vertices and edges can have properties (data associated with them). Declare the ones your app needs, each with a default value:

```swift
enum Label: VertexProperty {
    static let defaultValue = ""
}

enum Weight: EdgeProperty {
    static let defaultValue = 0.0
}

extension VertexPropertyValues {
    var label: String {
        get { self[Label.self] }
        set { self[Label.self] = newValue }
    }
}

extension EdgePropertyValues {
    var weight: Double {
        get { self[Weight.self] }
        set { self[Weight.self] = newValue }
    }
}
```

No properties are built in. Examples in this documentation that use names such as `label` and `weight` expect declarations like these.

```swift
var cityMap = AdjacencyList()

// Add cities with a label
let sanFrancisco = cityMap.addVertex { $0.label = "San Francisco" }
let losAngeles = cityMap.addVertex { $0.label = "Los Angeles" }

// Add road with distance
cityMap.addEdge(from: sanFrancisco, to: losAngeles) {
    $0.weight = 383.0  // miles
}

// Access properties
print(cityMap[sanFrancisco].label)  // "San Francisco"
cityMap[sanFrancisco].label = "SF"
```

### Alternative: KeyedGraph

When your data already has identifiers, use them as vertices. A `KeyedGraph` stores one value for every vertex and edge, so there are no properties to declare and no descriptors to keep:

```swift
struct Town {
    var population: Int
}

var towns = KeyedGraph<String, Town, Double>()
towns["San Francisco"] = Town(population: 815_201)
towns["Los Angeles"] = Town(population: 3_820_914)
towns.addEdge(from: "San Francisco", to: "Los Angeles", value: 383.0)

print(towns["Los Angeles"]?.population ?? 0)  // 3820914
```

### Alternative: InlineGraph

For graphs where vertices and edges ARE your data types (not just IDs with separate properties), use `InlineGraph`:

```swift
// Define your types
struct City: Hashable {
    let name: String
    let population: Int
}

struct Road: EdgeProtocol, Hashable {
    let source: City
    let destination: City
    let distance: Double
}

// Create graph - vertices and edges are the actual data
var map: InlineGraph<City, Road> = InlineGraph()

let sf = City(name: "San Francisco", population: 815201)
let la = City(name: "Los Angeles", population: 3820914)

map.addEdge(Road(source: sf, destination: la, distance: 383.0))

// Direct access to your types (no property maps needed)
for vertex in map.vertices() {
    print("\(vertex.name): \(vertex.population) people")
}
```

**When to use `InlineGraph`:**
- Your vertices/edges are domain objects, not just identifiers
- You want strong typing without property map indirection
- Data is inseparable from graph structure

**When to use `AdjacencyList`:**
- You need flexible, dynamic properties
- Vertices are just identifiers with attached data
- You want to add/remove properties at runtime

## Running Your First Algorithm

Let's find the shortest path in our city map:

```swift
// Find shortest path using Dijkstra's algorithm
if let path = cityMap.shortestPath(
    from: sanFrancisco,
    to: losAngeles,
    using: .dijkstra(weight: .nonnegative(.property(\.weight)))
) {
    print("Distance: \(path.edges.count) segments")
    
    // Print the route
    for vertex in path.vertices {
        print("→ \(cityMap[vertex].label)")
    }
}
```

### Algorithm Selection

Swift Graphs uses a **strategy pattern** - you choose the algorithm at the call site:

```swift
// Dijkstra for non-negative weights
cityMap.shortestPath(from: sanFrancisco, to: losAngeles, using: .dijkstra(weight: .nonnegative(.property(\.weight))))

// A* with an estimate of the remaining distance, which must never be too high
let goal = losAngeles
cityMap.shortestPath(
    from: sanFrancisco,
    to: goal,
    using: .aStar(weight: .nonnegative(.property(\.weight)), heuristic: .init { city, _ in city == goal ? 0 : 10 })
)

// Bellman-Ford for negative weights
cityMap.shortestPath(from: sanFrancisco, to: losAngeles, using: .bellmanFord(weight: .property(\.weight)))
```

## Graph Traversal

Explore a graph systematically:

```swift
// Breadth-first search
let bfsResult = socialNetwork.traverse(from: alice, using: .bfs())
print(bfsResult.vertices == [alice, bob, carol, dave])  // true

// Depth-first search
let dfsResult = socialNetwork.traverse(from: alice, using: .dfs())
print(dfsResult.vertices == [alice, bob, dave, carol])  // true
```

## Complete Example: Route Planning

Here's a complete example putting it all together:

```swift
import Graphs

// Create a transportation network with travel times (in minutes)
var transit = KeyedGraph<String, Void, Double>()

// Add stations
for station in ["Downtown", "Airport", "University", "Mall", "Beach"] {
    transit[station] = ()
}

// Add routes
transit.addEdge(from: "Downtown", to: "Airport", value: 25)
transit.addEdge(from: "Downtown", to: "University", value: 15)
transit.addEdge(from: "Downtown", to: "Mall", value: 10)
transit.addEdge(from: "University", to: "Airport", value: 20)
transit.addEdge(from: "Mall", to: "Beach", value: 20)
transit.addEdge(from: "Airport", to: "Beach", value: 35)

// Find the fastest route
if let route = transit.shortestPath(
    from: "University",
    to: "Beach",
    using: .dijkstra(weight: .nonnegative(.value { $0 }))
) {
    print("Fastest route from University to Beach:")
    for (station, edge) in zip(route.vertices, route.edges) {
        print("  \(station) →[\(transit[edge]) min]")
    }
    print("  Beach")

    let totalTime = route.edges.reduce(0) { $0 + transit[$1] }
    print("Total travel time: \(totalTime) minutes")
}
```

Output:
```
Fastest route from University to Beach:
  University →[20.0 min]
  Airport →[35.0 min]
  Beach
Total travel time: 55.0 minutes
```

## What's Next?

Now that you've created your first graph, explore these topics:

### Learn Core Concepts

- <doc:GraphConcepts>
- <doc:ProtocolOrientedDesign>
- <doc:PropertiesAndPropertyMaps>

### Choose the Right Graph Type

- <doc:ChoosingGraphType>

### Explore Algorithms

- <doc:AlgorithmsCatalog>

### Advanced Topics

- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>
- <doc:PluggableArchitecture>

## Common Patterns

### Building from Edge List

```swift
var graph = AdjacencyList()

// Add all vertices first
let vertices = (0 ..< 4).map { _ in graph.addVertex() }

// Then add edges
let edges = [
    (0, 1), (1, 2), (2, 3), (3, 0)  // Indices into vertices array
]

for (from, to) in edges {
    graph.addEdge(from: vertices[from], to: vertices[to])
}
```

### Querying Graph Properties

```swift
// Check if graph is connected
let components = graph.connectedComponents()
if components.componentCount == 1 {
    print("Graph is connected")
}

// Check vertex degree
let degree = graph.degree(of: alice)
print("Alice has \(degree) connections")

// Find all neighbors
let neighbors = graph.successors(of: alice)
for neighbor in neighbors {
    print("  → \(graph[neighbor].label)")
}
```

### Working with Weighted Graphs

```swift
// Uniform weights (all edges have same cost)
let path = graph.shortestPath(
    from: start,
    to: goal,
    using: .dijkstra(weight: .nonnegative(.uniform(1.0)))
)

// Custom weight calculation
let slowerPath = graph.shortestPath(
    from: start,
    to: goal,
    using: .dijkstra(weight: .nonnegative(.init { edge, graph in
        // Custom logic
        return graph[edge].weight * 1.5
    }))
)
```

## Tips for Success

1. **Start with `AdjacencyList`** - It works well for most use cases
2. **Use descriptive labels** - Makes debugging easier
3. **Choose algorithms wisely** - Different algorithms for different constraints
4. **Leverage properties** - Store application-specific data in vertex/edge properties
5. **Explore the protocol hierarchy** - Understanding protocols helps you use the library effectively

## Getting Help

- Read the <doc:GraphConcepts> for deeper understanding
- Check the algorithm documentation for usage examples
- Review the test suite in the repository for more examples

Ready to dive deeper? Continue with <doc:GraphConcepts>.
