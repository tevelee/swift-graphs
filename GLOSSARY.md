# Swift Graphs

## Flow networks

**Residual network**. For a given flow, each original edge contributes a forward arc with its remaining capacity and a backward arc with the amount of flow that can be cancelled.

**Backward residual arc**. Traversing this arc reduces flow on its paired original edge. An original edge in the opposite direction has its own independent capacity and residual arcs.
