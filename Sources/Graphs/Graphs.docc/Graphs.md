# ``Graphs``

Find routes, schedule dependencies, match pairs and analyze networks in Swift.

## Where to start

- <doc:GettingStarted> takes you from package installation to a working train timetable.
- <doc:ReusingResults> shows when to save, resume or memoize a search.
- <doc:Recipes> starts from a real problem and shows a runnable solution.
- <doc:APIShowcase> compares strategies on one road network and shows how to generate, combine and save graphs.
- <doc:ChoosingGraphType> helps you select storage for your existing data.
- <doc:GraphConcepts> explains capabilities, direction and connectivity.
- <doc:AlgorithmsCatalog> compares algorithms by problem and lists the required traits.

## Core Concepts

Learn the foundational ideas behind Swift Graphs:

- <doc:ProtocolOrientedDesign>
- <doc:Architecture>
- <doc:PluggableArchitecture>
- <doc:PropertiesAndPropertyMaps>
- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>

## Guides

- <doc:Migration>
- <doc:AddingAnAlgorithm>
- <doc:ChoosingStorageBackend>

## Graph Types

Swift Graphs provides multiple graph implementations optimized for different use cases:

### Primary Implementations

- ``AdjacencyList`` - Mutable sparse graphs with library-generated descriptors
- ``KeyedGraph`` - Your own identifiers as vertices, with a value on every vertex and edge
- ``InlineGraph`` - Vertices and edges that are the data themselves
- ``AdjacencyMatrix`` - Dense graphs with O(1) edge lookup
- ``BipartiteAdjacencyList`` - Two-colored graphs for matching problems
- ``GridGraph`` - 2D spatial graphs for pathfinding
- ``LazyIncidenceGraph`` - On-demand computation for large graphs

### Graph Families

On-demand generator graphs for standard graph-theory structures:

- ``CompleteGraph`` - Complete graph Kₙ with `CompleteGraph(count: n)`, or K₃,₃ with `CompleteGraph(m: 3, n: 3)`
- ``PathGraph`` - Directed path P_n: 0→1→2→…→(n-1)
- ``CycleGraph`` - Directed cycle C_n
- ``StarGraph`` - Hub-and-spokes S_n (hub vertex `n`, leaves `0..<n`)
- ``WheelGraph`` - Hub connected to a cycle W_n
- ``LadderGraph`` - 2×n ladder with rungs
- ``HypercubeGraph`` - Boolean hypercube Q_n
- ``CompleteBipartiteGraph`` - Complete bipartite K_{m,n}
- ``PetersenGraph`` - The classic Petersen graph

### Graph Views

Lazy, zero-copy views that wrap an existing graph:

- **Product views** - ``CartesianProductGraph``, ``TensorProductGraph``, ``StrongProductGraph``, ``LexicographicProductGraph``
- **Structural views** - Filtered, Reversed, Undirected, Complement
- **Cancellation** - ``CancellableGraphView`` lets a cancelled task stop any algorithm

### Choosing a Graph Type

See <doc:ChoosingGraphType> for detailed guidance.

## Algorithms

Swift Graphs includes comprehensive algorithm implementations. See <doc:AlgorithmsCatalog> for a complete guide to all available algorithms.

### Shortest Paths & Pathfinding

- **Dijkstra's Algorithm** - Single-source shortest paths (non-negative weights)
- **A\* Search** - Heuristic-guided pathfinding
- **Bellman-Ford** - Handles negative weights, detects negative cycles
- **SPFA** - Faster alternative to Bellman-Ford for negative weights
- **Floyd-Warshall** - All-pairs shortest paths
- **Johnson's Algorithm** - All-pairs with sparse graphs
- **Contraction Hierarchy** - Preprocess once for very fast repeated queries

### Graph Traversal

- **Depth-First Search (DFS)** - With preorder, postorder, inorder variants
- **Breadth-First Search (BFS)** - Level-by-level exploration
- **Best-First Search** - Priority-guided traversal
- **Iterative Deepening DFS** - Memory-efficient depth-limited search

### Graph Analysis

- **Connected Components** - Find connected subgraphs
- **Strongly Connected Components** - Directed graph components
- **Articulation Points & Bridges** - Find critical vertices and edges
- **Cycle Detection** - Identify cycles in graphs
- **Bipartiteness** - Two-coloring detection
- **Planarity** - Planarity testing, embedding, and straight-line drawing
- **Vertex Ordering** - Smallest-last and Reverse Cuthill-McKee orderings

### Optimization Problems

- **Minimum Spanning Tree** - Kruskal, Prim, Borůvka algorithms
- **Maximum Flow** - Ford-Fulkerson, Edmonds-Karp, Dinic algorithms
- **Minimum Cost Flow** - Successive Shortest Paths algorithm
- **Minimum Cut** - Stoer-Wagner global minimum cut
- **Graph Coloring** - Greedy, DSatur, Welsh-Powell algorithms
- **Topological Sort** - DAG ordering
- **Matching** - Edmonds’ blossom for general graphs, Hopcroft–Karp for bipartite graphs, Hungarian for minimum-cost assignment

### Special Paths

- **Eulerian Paths** - Visit every edge exactly once
- **Hamiltonian Paths** - Visit every vertex exactly once
- **K-Shortest Paths** - Find multiple paths
- **All Paths** - Enumerate every simple path between two vertices

### Centrality Measures

- **Degree Centrality** - Simple importance based on connections
- **PageRank** - Link-based importance for web graphs
- **Betweenness Centrality** - Bottleneck and bridge identification
- **Closeness Centrality** - Average distance to all vertices
- **Eigenvector Centrality** - Recursive importance measure

### Random Graphs

- **Erdős-Rényi** - Random edge probability
- **Barabási-Albert** - Scale-free networks
- **Watts-Strogatz** - Small-world networks

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:Recipes>
- <doc:GraphConcepts>
- <doc:ChoosingGraphType>

### Core Concepts

- <doc:ProtocolOrientedDesign>
- <doc:Architecture>
- <doc:PluggableArchitecture>
- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>
- <doc:PropertiesAndPropertyMaps>

### Guides

- <doc:ReusingResults>
- <doc:Migration>
- <doc:AddingAnAlgorithm>
- <doc:ChoosingStorageBackend>

### Graph Implementations

- ``AdjacencyList``
- ``KeyedGraph``
- ``WeightedGraph``
- ``InlineGraph``
- ``AdjacencyMatrix``
- ``BipartiteAdjacencyList``
- ``GridGraph``
- ``LazyIncidenceGraph``

### Graph Families

- ``CompleteGraph``
- ``PathGraph``
- ``CycleGraph``
- ``StarGraph``
- ``WheelGraph``
- ``LadderGraph``
- ``HypercubeGraph``
- ``CompleteBipartiteGraph``
- ``PetersenGraph``

### Graph Product Views

- ``CartesianProductGraph``
- ``TensorProductGraph``
- ``StrongProductGraph``
- ``LexicographicProductGraph``

### Graph Protocols

- ``Graph``
- ``IncidenceGraph``
- ``BidirectionalGraph``
- ``VertexListGraph``
- ``EdgeListGraph``
- ``AdjacencyGraph``
- ``MutableGraph``
- ``PropertyGraph``

### Algorithms

- <doc:AlgorithmsCatalog>

### Supporting Types

- ``Path``
- ``CostDefinition``
- ``NonnegativeWeight``
- ``Nonnegative``
- ``TraversalResult``
- ``GraphColoring``
- ``ConnectedComponentsResult``
- ``MinimumCostFlowResult``
- ``PlanarEmbedding``
- ``PlanarEmbeddingResult``
- ``PlanarDrawing``
- ``VertexOrdering``
