# ``Graphs``

Find routes, schedule dependencies, match pairs and analyze networks in Swift.

## Where to start

- <doc:GettingStarted> takes you from package installation to a working train timetable.
- <doc:LazyQueries> helps you take just the paths, groups or source rows you need.
- <doc:UnderstandingLaziness> traces the work behind the first result and each later request.
- <doc:ReusingResults> shows when to save, resume or memoize a search.
- <doc:VerifyingResults> checks saved orders, cycles, bipartitions, matchings and flows.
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
- <doc:NumbersAndOverflow>
- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>

## Guides

- <doc:Migration>
- <doc:Stability>
- <doc:AddingAnAlgorithm>
- <doc:ChoosingStorageBackend>

## Graph Types

Swift Graphs provides multiple graph implementations optimized for different use cases:

### Primary Implementations

- ``AdjacencyList`` - Mutable sparse graphs with library-generated descriptors
- ``KeyedGraph`` - Your own identifiers as vertices, with a value on every vertex and edge
- ``InlineGraph`` - Vertices and edges that are the data themselves
- ``AdjacencyMatrix`` - Dense graphs with fast edge lookup
- ``BipartiteAdjacencyList`` - Two-colored graphs for matching problems
- ``GridGraph`` - 2D spatial graphs for pathfinding
- ``LazyIncidenceGraph`` - On-demand computation for large graphs
- ``LazyTree`` - A root and an on-demand collection of children for each vertex
- ``IndexedRootedTree`` - Indexed parent links, depths and subtree views. See <doc:RootedTrees>.

### Graph Families

On-demand generator graphs for standard graph-theory structures:

- ``CompleteGraph`` - Complete graph Kₙ with `CompleteGraph(vertexCount: n)`, or K₃,₃ with `CompleteGraph(leftCount: 3, rightCount: 3)`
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

- **Product views** - ``GraphProducts``, ``CartesianProductGraph``, ``TensorProductGraph``, ``StrongProductGraph``, ``LexicographicProductGraph``
- **Structural views** - Filtered, Reversed, Undirected, Complement
- **Subgraphs** - <doc:Subgraphs> covers finite selections, spanning subgraphs and cut edges
- **Cancellation** - ``CancellableGraphView`` lets a cancelled task stop any algorithm

### Choosing a Graph Type

See <doc:ChoosingGraphType> for detailed guidance.

## Algorithms

Start with <doc:AlgorithmInterfaces> to choose a strategy, pass a comparison closure or combine algorithms. See <doc:AlgorithmsCatalog> for the available options, defaults and required traits.

### Shortest Paths & Pathfinding

- **Fewest hops** - BFS and bidirectional BFS
- **Nonnegative costs** - Dijkstra, bidirectional Dijkstra, uniform-cost search, 0–1 BFS and Dial
- **Route objectives** - Widest, minimax, time-dependent and multi-objective paths
- **Planning** - D* Lite, Lifelong Planning A*, anytime A*, Anytime Repairing A* and conflict-based search
- **Grid routes** - Jump Point Search and Theta*
- **Heuristic search** - A*, IDA* and landmark estimates
- **Bellman-Ford** - Handles negative weights, detects negative cycles
- **SPFA** - Queue-based relaxation for signed weights
- **Floyd-Warshall** - All-pairs shortest paths
- **Johnson's Algorithm** - All-pairs with sparse graphs
- **Contraction Hierarchy** - Preprocess once for very fast repeated queries

### Graph Traversal

- **Depth-First Search (DFS)** - With preorder, postorder, inorder variants
- **Breadth-First Search (BFS)** - Level-by-level exploration
- **Best-First Search** - Priority-guided traversal
- **Iterative Deepening DFS** - Repeated searches with increasing depth limits
- **Orbits** - First-visit indexing and Floyd cycle detection

### Graph Analysis

- **Connected Components** - Find connected subgraphs
- **Strongly Connected Components** - Directed graph components
- **Articulation Points & Bridges** - Find critical vertices and edges
- **Cycle Detection** - Identify cycles in graphs
- **Bipartiteness** - Two-coloring detection
- **Planarity** - Planarity testing, embedding, and straight-line drawing
- **Vertex ordering** - Largest degree first, smallest-last and reverse Cuthill–McKee
- **Structural properties** - Connectivity, tree checks and graph isomorphism
- **Cliques and communities** - Bron–Kerbosch and Louvain

### Optimization Problems

- **Minimum Spanning Tree** - Kruskal, Prim, Borůvka algorithms
- **Maximum Flow** - Ford-Fulkerson, Edmonds-Karp, Dinic algorithms
- **Minimum Cost Flow** - Successive Shortest Paths algorithm
- **Minimum Cut** - Stoer-Wagner global minimum cut
- **Graph Coloring** - Greedy, DSatur, Welsh-Powell algorithms
- **Acyclic graphs** - DFS or Kahn ordering, generations, transitive reduction and <doc:TopologicalPropagation>
- **Matching** - Edmonds’ blossom for general graphs, Hopcroft–Karp for bipartite graphs, Hungarian for minimum-cost or maximum-score assignment

### Special Paths

- **Eulerian Paths** - Visit every edge exactly once
- ``HamiltonianQueries`` - Visit every vertex exactly once
- **K-Shortest Paths** - Yen’s algorithm for simple paths in cost order
- **All Paths** - Enumerate every simple path between two vertices

### Centrality Measures

- **Degree Centrality** - Simple importance based on connections
- **PageRank** - Link-based importance for web graphs
- **Betweenness Centrality** - Bottleneck and bridge identification
- **Closeness and harmonic centrality** - Rank vertices by outgoing distances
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
- <doc:DirectedAcyclicGraphs>
- <doc:TopologicalPropagation>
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
- <doc:VerifyingResults>
- <doc:Migration>
- <doc:Stability>
- <doc:AddingAnAlgorithm>
- <doc:ChoosingStorageBackend>

### Lazy Queries

- <doc:LazyQueries>
- <doc:UnderstandingLaziness>
- ``IncidenceGraph/lazy``
- ``LazyGraphQueries``
- ``LazyComponentQueries``
- ``LazyAllPairsQueries``
- ``LazyAlgorithmResults``
- ``WeakComponentSequenceAlgorithm``
- ``StrongComponentSequenceAlgorithm``
- ``ShortestPathSequenceAlgorithm``
- ``MaximalCliqueSequenceAlgorithm``

### Graph Implementations

- ``AdjacencyList``
- ``KeyedGraph``
- ``WeightedGraph``
- ``InlineGraph``
- ``AdjacencyMatrix``
- ``BipartiteAdjacencyList``
- ``GridGraph``
- ``LazyIncidenceGraph``
- ``LazyTree``

### Tree Queries

- <doc:ProducingTrees>
- <doc:RootedTrees>
- ``SearchTreeAlgorithm``
- ``DominatorTree``
- ``DominatorForest``
- ``DominatorsAlgorithm``
- ``IterativeDominators``
- ``IndexedRootedTree``
- ``IndexedTree``
- ``IndexedForest``
- ``IndexedRootedForest``
- ``ForestIndex``
- ``AncestorIndex``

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

### Ordered Views

- ``DAGView``

### Subgraph views

- <doc:Subgraphs>
- ``InducedSubgraph``

### Graph Product Views

- ``GraphProducts``
- ``CartesianProductGraph``
- ``TensorProductGraph``
- ``StrongProductGraph``
- ``LexicographicProductGraph``

### Graph Protocols

- ``Graph``
- ``IncidenceGraph``
- ``BidirectionalGraph``
- ``VertexListGraph``
- ``DirectedAcyclicGraph``
- ``TopologicallyOrderedGraph``
- ``Forest``
- ``RootedForest``
- ``Tree``
- ``RootedTree``
- ``EdgeListGraph``
- ``AdjacencyGraph``
- ``MutableGraph``
- ``PropertyGraph``
- ``VertexValuedGraph``
- ``EdgeValuedGraph``

### Algorithms

- <doc:AlgorithmsCatalog>

### Supporting Types

- ``GraphPath``
- ``PathIn``
- ``CostDefinition``
- ``NonnegativeWeight``
- ``Nonnegative``
- ``TraversalResult``
- ``GraphColoring``
- ``AllPairsQueries``
- ``ComponentQueries``
- ``ConnectedComponentsResult``
- ``MinimumCostFlowResult``
- ``PlanarEmbedding``
- ``PlanarEmbeddingResult``
- ``PlanarDrawing``
- ``VertexOrdering``
