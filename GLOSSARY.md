# Swift Graphs

Swift Graphs describes graphs by what a caller can ask of them. The same algorithm can follow roads stored in a graph or legal moves generated from a game position.

## Language

### Graph structure and identity

**Vertex**. An element of a graph that can be an endpoint of an **edge**. A vertex with no incident edges is isolated and still belongs to the graph.
_Avoid_ “node” for a graph vertex.

**Edge**. A connection with a source and a destination. The endpoints can be the same **vertex**, in which case the edge is a loop.
_Avoid_ “link” for a graph edge.

**Descriptor**. A value used to refer to a **vertex** or **edge** in the graph being queried. Equal edge values in an inline graph share a descriptor. A coordinate can be a vertex descriptor, and a **graph view** can give an edge a different descriptor from its base graph.
_Avoid_ “index” when the descriptor has no positional meaning.

**Parallel edges**. Distinct **edges** with the same source and destination. An inline graph counts repeated equal edge values separately. Give two roads from A to B distinct **descriptors** to assign independent tolls.

**Edge identity**. A key shared by both **incidences** of an undirected **edge**. In an undirected view, the base edge descriptor supplies the key. Two equal inline roads share one key and contribute four incidences.

**Reciprocal edges**. Two directed **edges** with opposite endpoints, one from A to B and one from B to A. Each has its own identity and can carry its own properties.

**Edge lifetime**. The interval from inserting a stored **edge** to removing or replacing it. A later edge can reuse its **descriptor** with fresh properties and incidences.

**Incidence**. The relationship between an **edge** and one of its endpoints. Outgoing incidence at a **vertex** identifies edges with that source, and incoming incidence identifies edges with that destination.

**Incidence graph**. A graph that exposes outgoing **incidences** at a given **vertex** and the endpoints of each edge. A caller can follow connections from a known vertex using this capability.

**Vertex list graph**. A graph that can enumerate every **vertex**, including isolated ones. For a graph that also exposes **incidence**, exploration can start a new traversal in each component.

**Bidirectional graph**. A graph that exposes both incoming and outgoing **incidences** at each **vertex**. A one-way road from A to B appears among A's outgoing edges and B's incoming edges.

**Adjacency**. The relationship between neighboring **vertices** that share an **edge**. When direction matters, a successor is reached by an outgoing edge and a predecessor by an incoming edge.

**Degree**. The number of **incidences** at a **vertex**. For a directed graph, in-degree counts incoming incidences and out-degree counts outgoing ones, so parallel edges can give a vertex a higher degree than its number of neighbors.

### Graph views and snapshots

**Graph view**. A graph whose vertices, edges, or properties are derived from one or more base graphs. A reversed view exchanges the source and destination of each **edge**.

**State-expanded graph view**. A **graph view** in which a **vertex** pairs a base vertex with the state carried along the route. Taking a base **edge** can change that state or be disallowed. Returning to the same room with a key reaches a different vertex in the view.

**Vertex-induced subgraph**. A selection of vertices and all edges whose endpoints are both selected. A selected vertex stays in the subgraph even when it has no retained edges.

**Edge-induced subgraph**. A selection of edges and exactly their endpoints. Selecting the two legs of a triangle excludes the third edge.

**Spanning subgraph**. A subgraph that contains every original vertex, including any vertices isolated by removing edges.

**Undirected view**. A **graph view** in which each base **edge** can be followed in either direction. A loop contributes two incidences at its **vertex** but appears once in the edge list.

**Cancellable view**. A **graph view** whose **vertices** and **edges** run out once the current task is cancelled, so that any algorithm reading it stops. What the algorithm returns then is incomplete and is replaced by an error.

**Oriented incidence**. One occurrence of a base **edge** at a **vertex** in an **undirected view**. Outgoing occurrences point away from the queried vertex and incoming occurrences point toward it, with both orientations identifying the same base edge.

**Keyed graph**. A graph whose **vertices** are identified by the caller's own keys, with a value stored on every vertex and **edge**. Changing the value of a module named Core leaves the edges of Core in place, because only the key is its **descriptor**.

**Lazy incidence graph**. A graph that supplies outgoing **edges** when a **vertex** is queried. Enumerating its vertices is a separate capability that requires a supplied vertex collection.

**Memoization**. Saving a computed answer under its input key for later reads. A memoized graph saves incidence rows by vertex. A memoized **property map** saves values by key, including a missing route represented by `nil`. See [Reusing Results Across Calls](Sources/Graphs/Graphs.docc/Concepts/ReusingResults.md).

**Incidence snapshot**. A fixed record of the outgoing **incidences** of a finite graph or of the part reachable from chosen roots. It retains the original **descriptors** and includes isolated roots, while separately stored properties stay with the base graph.

**Graph product**. A graph whose **vertices** are pairs, one from each factor graph. In a Cartesian product a step follows an **edge** in one factor while the other coordinate stays fixed.

### Properties and costs

**Property map**. An association that supplies a value for a key, commonly the **descriptor** of a vertex or edge. A map can read a toll from an existing road record, and a mutable map can let an algorithm write distances into caller-owned storage.

**Caller-owned property map**. A **property map** supplied by the caller as input, output, or both. An algorithm can read tolls from an application's road records or write scores into an existing field.

**Property map override**. A replacement value for a selected key in a **property map**. An absent override falls back to the base map, and an explicit nil overrides the base when nil is a valid value.

**Property key**. A typed identifier for a vertex or edge property with a defined default value. The **descriptor** selects the graph element, and the property key selects the value on that element.

**Computed property**. A vertex or edge property derived when read. A **graph view** can supply a computed toll while continuing to expose the road's stored length.

**Cost definition**. The rule that assigns a weight to an **edge** for a particular calculation. On the same roads, weighting by toll finds the cheapest **path** and weighting by travel time finds the fastest.

**Nonnegative weight**. A weight of zero or more, as distances and travel times are. **Algorithm strategies** that extend the cheapest known **path** first need them, because a negative weight further on could make a path they already passed over cheaper.

**Bottleneck path**. A route judged by an extreme edge value. A widest path maximizes its smallest capacity. A minimax path minimizes its largest cost.

**Flow field**. A shared lookup from each reachable vertex to the next step toward a nearest destination. It follows a search tree in reverse and does not model network flow capacities.

**Pareto frontier**. The set of cost vectors where improving one objective requires worsening another. Two routes with equal costs contribute one vector.

**Landmark**. A selected vertex with precomputed distances used to estimate the remaining cost to a destination. ALT applies the triangle inequality to these distances in A*.

**FIFO timetable**. A travel rule in which being ready for the same leg earlier cannot make the earliest possible arrival later. The rule includes waiting for a service.

**Jump point**. A grid cell where a search along a direction can stop to consider a turn, an obstacle-induced choice or the goal.

**Waypoint**. A position on a geometric route. A straight segment between two waypoints can cross multiple grid cells.

**Agent schedule**. An agent's position at each tick, starting at time zero. Consecutive equal positions represent a wait. The agent occupies its final position after the schedule ends.

**Incremental planner**. A retained search that repairs a route after edge costs or an endpoint change. D* Lite keeps the destination fixed. Lifelong Planning A* keeps the start fixed.

**Anytime search**. A search that yields a feasible solution and can resume to improve its cost or prove optimality.

**Heuristic**. An estimate of the remaining cost from a **vertex** to the destination. For a route weighted by road length, straight-line distance gives a lower bound on the length still to travel.

### Traversal and search

**Algorithm strategy**. A caller-selectable way to perform a graph operation. For example, a shortest-distance query can use breadth-first search for unit costs or Dijkstra for nonnegative weights.

**Traversal**. An exploration that returns the visited **vertices** and **edges** together in traversal order. The chosen strategy determines which visits belong to the result.

**Search**. An exploration that yields **visits** as the caller advances it. The caller can stop after a matching **vertex** and leave the rest of the graph unexplored.

**Visit**. One step of a **search**. It names the **vertex** reached and can report its distance or depth and the route from the **origin**.

**Origin**. The starting **vertex** of a route. In a **search** from several stations, each settled destination has one winning origin. Two stations can tie for the best travel time.

**Discovery**. The first time a search accepts a **vertex**. A discovery limit counts the source and can stop a breadth-first search from adding more vertices to the queue.

**Expansion**. Examining a **vertex** to explore its outgoing edges. A search can discover a vertex before it expands it. A reopened vertex can consume another expansion.

**Traversal policy**. A rule for accepting a candidate edge during exploration. Rejecting a step from A to B leaves B eligible for discovery along another **edge**.

**Algorithm observation**. A way for a caller to receive events synchronously during an algorithm run, such as the discovery of a **vertex**. A **traversal policy** supplies any decision about whether to follow an edge.

**Reachable set**. The **vertices** accessible from a source by following allowed outgoing **edges**, including the source itself. With several sources, the result is the union of their reachable sets.

**Search tree**. A **rooted tree** with one chosen parent edge per included non-root vertex. Breadth-first search keeps its discovered frontier. Weighted searches such as Dijkstra keep only settled vertices.

**Predecessor tree**. The chosen **paths** from one source to reachable vertices. A single-source shortest-path result chooses one incoming edge per reachable non-root vertex even when other routes tie.

**Tree edge**. An **edge** used to reach a child **vertex** from its parent in a search tree. In a **DFS forest**, the edge that first discovers a non-root vertex is its tree edge.

**Traversal depth**. The number of **edges** from the root to a **vertex** in the current search tree. A depth-first search can reach a vertex by a longer route even when a shorter **path** exists.

**DFS revisit policy**. A rule for deciding whether a finished **vertex** can be explored again. With `.whenShallower`, a new route must have a smaller **traversal depth** than the previous visit.

**DFS forest**. The depth-first trees discovered in one pass over an ordered sequence of roots. Discovery is shared across roots, so a previously reached **vertex** cannot start another tree and each non-root vertex has one parent **edge**.

**Orbit**. The sequence obtained by following one stable successor from a starting **vertex** until a vertex repeats. The cycle start counts the steps before the first lap, and the period counts the steps in one lap.

### Paths and distances

**Path**. An ordered sequence of **vertices** and the **edges** taken between them, including the source and destination vertices. Two paths can visit the same vertices and still differ in their choice of **parallel edges**. Such paths are not equal.

**Simple path**. A **path** that visits each of its **vertices** at most once. A limit on path length counts edges, so a simple path of length two visits three vertices.

**Predecessor edge**. The particular **edge** by which a **path** reaches a **vertex**. Following predecessor edges back to the source reconstructs the route even when **parallel edges** connect the same vertices.

**Settled distance**. A distance that a **search** has established as final. Dijkstra can discover a vertex through an expensive direct edge and improve its distance before settling it.

**Unweighted distance**. The minimum number of allowed **edges** from a source to a destination. With several sources it is the minimum from any source, so each source is at distance zero.

**Shortest distance**. The minimum total weight from a source to a reachable destination under the chosen **cost definition**. Two different **paths** can realize the same shortest distance.

**Shortest path**. A **path** of minimum total weight under a given **cost definition**. Unit weights make the minimum cost equal to the **unweighted distance**.

**All shortest paths**. Every **simple path** tied for minimum cost for the specified endpoints. Routes that use different **parallel edges** count separately.

**Shortest path count**. The number of **shortest paths** between two vertices. The default breadth-first count uses **unweighted distance**. A two-edge trip and a three-edge trip can take the same time, but only the former can have the fewest edges.

**Longest path**. The **path** of greatest total weight under a given **cost definition** in a graph where no route repeats. When **edges** carry the days each step takes, it is the critical path that decides when the whole plan can finish.

**Critical path**. A longest path in a dependency network whose edge costs represent durations. Several paths can tie. The **longest path subgraph** between two endpoints contains every vertex and edge on at least one such path.

**Topological propagation**. Sending a value along each outgoing edge after a vertex has received all contributions from its predecessors. Addition can count paths, while set union records distinct reachable vertices.

**K shortest paths**. Up to *k* distinct **paths** between two vertices, ordered by increasing cost with ties allowed. If only one route has minimum cost, the second result can be more expensive.

**All-pairs shortest paths**. Shortest-distance and path information for every ordered pair of **vertices**. In a directed graph, A can have a finite **shortest distance** to B while B cannot reach A.

**Negative cycle**. A directed cycle whose **edge** weights sum to a negative value. Any route through the cycle can lower its cost by repeating it, so there is no finite minimum for a destination reachable by that route.

### Connectivity, ordering, and spanning trees

**Weakly connected component**. A maximal set of **vertices** connected when **edge** direction is ignored. A lone edge from A to B puts both vertices in the same weakly connected component.

**Strongly connected component**. A maximal set of **vertices** in which each can reach every other by following directed **edges**. With only A → B, A and B belong to separate strongly connected components.

**Vertex partition**. Disjoint groups of **vertices** with a group index for each assigned vertex. A community detection result can supply the groups.

**Quotient graph**. A graph with one **vertex** per group in a **vertex partition**. Each directed **edge** between two groups carries all the original edges crossing in that direction. Edges within a group or touching an unassigned vertex are omitted.

**Condensation**. The graph obtained by collapsing every **strongly connected component** into one **vertex**. It never has a cycle, so modules that import each other can be ordered as a group.

**Dominator**. For a fixed entry, a vertex on every path from the entry to a reachable destination. Each reachable vertex dominates itself. Its **immediate dominator** is its closest strict dominator, which is its parent in the **dominator tree**. The entry is the root and has no immediate dominator. With multiple entries, the **dominator forest** has one root per reachable vertex without a strict dominator, including every entry.

**Articulation point**. A **vertex** whose removal, together with its incident **edges**, increases the number of connected components in an undirected graph. In A–B–C, B is the articulation point.

**Bridge**. An **edge** whose removal increases the number of connected components in an undirected graph. Either of two **parallel edges** can be removed while the other still connects their endpoints.

**Topological order**. An ordering of all **vertices** in a directed graph in which every **edge** goes from an earlier vertex to a later one. Such an order exists exactly when the graph has no directed cycle.

**Directed acyclic graph (DAG)**. A directed graph with no directed cycle. A **topological order** lists each vertex once, including isolated vertices. Reversing every edge reverses a valid order.

**Forest**. A graph with no cycles after forgetting edge directions. Each component is a tree. A forest can be empty, and each isolated vertex counts as one tree.

**Tree**. A nonempty, connected **forest**. Ignoring direction, there is exactly one simple path between any two vertices. A tree can have a designated root.

**Rooted forest**. A **forest** oriented away from one root per component. Every non-root vertex has exactly one incoming edge. Removing edges from a rooted tree leaves a rooted forest.

**Rooted tree**. A nonempty tree with a designated root. The directed view points away from the root, so every other vertex has exactly one incoming edge from its parent.

**Leaf**. In a **rooted forest**, a **vertex** without children. The root is a leaf only if it is alone in its tree. Any other graph has no root to tell parents from children, so a leaf is a vertex of **degree** one, as a dead-end street is on a map.

**Binary incidence graph**. A graph with two independently optional outgoing **edge** positions per vertex, left and right. Position is independent of iteration order. Cycles and shared children are possible.

**Binary tree**. A **rooted tree** with binary positions. A **binary forest** is a **rooted forest** with those positions, including any isolated vertices.

**Subtree**. A vertex together with all of its descendants and their connecting edges. In a subtree view the chosen vertex becomes the new root.

**Height**. The longest downward distance in edges from a vertex to a leaf. Leaves have height zero. Depth counts edges from the root to the vertex.

**Lowest common ancestor**. The deepest vertex on both paths from the root to two vertices. If one vertex lies on the other's root path, it is their lowest common ancestor.

**Topological generation**. A set of **vertices** that can be processed together because all of their predecessors are in earlier generations. If Net and UI both depend only on Core, they share the generation after Core.

**Transitive reduction**. The fewest **edges** of an acyclic graph that keep the same **vertices** reachable from each other. If App depends on UI and UI depends on Core, a direct edge from App to Core is left out.

**Minimum spanning tree**. A set of **edges** of minimum total weight that connects every **vertex** of a connected graph without a cycle. An edge connects its **endpoints** whichever way it points. The single-tree query requires exactly one covered component. Giving Prim an explicit start vertex limits coverage to that component without designating a root.

**Minimum spanning forest**. One **minimum spanning tree** per connected component of an undirected graph. An isolated **vertex** contributes a tree with no edges.

### Flow networks and matching

**Capacity**. The maximum amount of flow an original **edge** can carry. Its remaining forward capacity is its capacity minus its current flow. An edge of an undirected graph can carry that amount either way, so it counts as two original edges, one in each direction.

**Unit cost**. In a flow network, the cost of sending one unit of flow along an **edge**. Sending three units along an edge with a unit cost of two contributes six to the total cost.

**Flow demand**. The amount of flow requested from source to sink in a minimum-cost flow problem. The demand is feasible when the network can carry that amount within its **capacities**.

**Minimum-cost flow**. A flow that meets a **flow demand** at the lowest total cost, using the **unit cost** of each edge and respecting its **capacity**. With no demand specified, the objective is to send as much flow as possible at the lowest cost for that amount.

**Residual network**. The graph of adjustments available to a given flow. Each original **edge** contributes a forward arc with its remaining **capacity** and a **backward residual arc** with the amount of flow that can be cancelled.

**Backward residual arc**. A direction in the **residual network** along which flow on one particular original **edge** can be reduced. An original edge in the opposite direction has its own **capacity** and residual arcs.

**Source-to-sink minimum cut**. A division of the **vertices** into a source side and a sink side that minimizes the total **capacity** of original edges directed from the source side to the sink side. A maximum-flow result can identify the source side by reachability along positive-capacity arcs in the final **residual network**.

**Global minimum cut**. A division of a graph into two nonempty sets of **vertices** that minimizes the total weight of the **edges** between them, whichever way they point. The two sides are chosen from the whole graph without fixing source or sink vertices.

**Bipartition**. A division of the **vertices** into left and right sets such that every **edge** joins vertices in opposite sets. Left and right name the sets independently of edge direction.

**Matching**. A set of **edges** with no shared **vertex**. A maximum matching contains as many pairs as possible, and either vertex in a pair has the other as its partner.

**Blossom**. An odd cycle in an alternating search tree that can be contracted to one **vertex** while searching for an **augmenting path**.

**Assignment**. A maximum **matching** with the least total edge cost, or the greatest total score, among all maximum matchings. The number of pairs always counts before their cost.

**Augmenting path**. In a **residual network**, a source-to-sink **path** whose arcs all have positive residual capacity. For a **matching**, it joins two unmatched vertices and alternates between unmatched and matched edges, so exchanging them adds one pair.

**Alternating path**. A **path** whose edges are in turn outside and inside a **matching**. Exchanging them adds a pair if the path is also an **augmenting path**. Otherwise, the partner of one vertex moves to another.

### Graph properties and analysis

**Eccentricity**. The greatest **shortest distance** from a **vertex** to any vertex in the graph. It is infinite if some destination is unreachable from that vertex.

**Radius**. The smallest **eccentricity** in a nonempty graph. A station that achieves the radius minimizes the worst travel time to any destination.

**Center**. The set of all **vertices** whose **eccentricity** equals the **radius**.

**Diameter**. The largest **eccentricity** in a nonempty graph. In a directed graph the diameter can be infinite even when the **radius** is finite.

**Periphery**. The set of all **vertices** whose **eccentricity** equals the **diameter**.

**Eulerian path**. A **path** that uses every **edge** exactly once and may revisit vertices. In an **undirected view**, the two **oriented incidences** count as one edge for this purpose.

**Hamiltonian path**. A **simple path** that visits every **vertex** exactly once. A Hamiltonian cycle also returns to its starting vertex.

**Graph isomorphism**. A one-to-one pairing of all **vertices** of two graphs that preserves the number and direction of **edges** between every pair. The pairing can match vertices with different **descriptors**.

**Proper coloring**. An assignment of colors to **vertices** with a different color at each end of every **edge**. A loop makes a proper coloring impossible because both endpoints are the same vertex.

**Maximal clique**. A set of pairwise adjacent **vertices** to which no other vertex can be added while preserving pairwise **adjacency**. A graph can have maximal cliques of different sizes.

**Maximum clique**. A clique with the largest number of **vertices** in the graph. Every **maximal clique** tied at that size is a maximum clique.

**PageRank personalization**. The relative weights for restarting a walk at each **vertex**, including when the walk reaches a vertex with no outgoing **edges**. A caller can supply these weights in one **property map** and receive the resulting scores in another.

### Planarity

**Planar embedding**. A description of how a graph can lie in the plane without crossings, given by a rotation system that lists the neighbors of each **vertex** in clockwise cyclic order. Swift Graphs uses the simple undirected form of the graph, dropping loops and counting each neighboring vertex once.

**Planar drawing**. A placement of **vertices** at integer grid coordinates that allows **edges** to be drawn as straight segments without crossings. The coordinates give one geometric realization of a **planar embedding**.

**Kuratowski subgraph**. A subgraph that certifies nonplanarity by having the shape of the complete graph on five vertices (K₅) or the complete bipartite graph with three vertices per side (K₃,₃), with edges possibly subdivided by intermediate **vertices**.
