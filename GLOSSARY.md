# Swift Graphs

## Traversal

**DFS forest**. The depth-first trees discovered in one pass over an ordered sequence of roots. All roots share discovery state, and each non-root vertex has one parent edge.

## Flow networks

**Residual network**. For a given flow, each original edge contributes a forward arc with its remaining capacity and a backward arc with the amount of flow that can be cancelled.

**Backward residual arc**. Traversing this arc reduces flow on its paired original edge. An original edge in the opposite direction has its own independent capacity and residual arcs.

## Graph views

**Oriented incidence**. One occurrence of a stored edge at a vertex. In the undirected view, outgoing incidences point away from the queried vertex and incoming incidences point toward it. The two orientations share a base edge descriptor. Parallel edges have distinct base descriptors.

## Graph mutation

**Edge lifetime**. The interval from inserting a stored edge to removing or replacing it. A storage backend can reuse a retired descriptor for a later edge. Incidences and properties belong to the edge that was live when they were written.

## Spanning trees

**Minimum spanning forest**. A minimum-weight spanning tree for each connected component of an undirected graph. Isolated vertices belong to the forest as trees with no edges. An explicit Prim start vertex selects the tree in that vertex's component.
