# Swift Graphs

## Traversal

**DFS forest**. The depth-first trees discovered in one pass over an ordered sequence of roots. All roots share discovery state, and each non-root vertex has one parent edge.

## Flow networks

**Residual network**. For a given flow, each original edge contributes a forward arc with its remaining capacity and a backward arc with the amount of flow that can be cancelled.

**Backward residual arc**. Traversing this arc reduces flow on its paired original edge. An original edge in the opposite direction has its own independent capacity and residual arcs.
