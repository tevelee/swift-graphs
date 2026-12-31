# Numbers and overflow

Know what a query returns when costs do not fit their number type.

## The rules

Weights, capacities and costs can have any numeric type, from `UInt8` to `Double`. All algorithms treat large sums of fixed-width integers the same way:

1. **A sum that is not the answer never matters.** A search compares many routes, cuts and pairings before it picks one. If one of the others does not fit the type, it still loses, and the answer stays the same.
2. **A route whose cost does not fit is no route.** The query returns `nil`, or `.infinite` where distances are a ``Cost``.
3. **A total that does not fit stops the program,** as `+` does in Swift. This applies to answers that always exist: the value of a maximum flow, the cost of a minimum-cost flow and the weight of a minimum cut.
4. **An answer without a cost is always returned.** The Hungarian algorithm returns pairs, and `edgesBreakingCycles(weight:)` returns edges. A minimum spanning forest is found too. Its `totalWeight` is `nil` if the final sum does not fit.

In this network the best route costs 300, which a `UInt8` cannot hold:

```swift
let roads = WeightedGraph<String, UInt8>(edges: [("Depot", "Hub", 200), ("Hub", "Shop", 100)])

roads.shortestDistance(from: "Depot", to: "Shop", using: .dijkstra())                              // nil
roads.shortestDistance(from: "Depot", to: "Shop", using: .dijkstra(weight: .value { UInt($0) }))  // 300
```

The second call keeps the small stored values and adds them up as `UInt`. Do the same whenever totals can outgrow the stored type. `Int` and `UInt` are wide enough for almost every graph.

## Floating-point numbers

A `Double` sum that grows too large becomes infinity, and an infinite cost still counts as a cost. A route over a road of weight `.infinity` is therefore found if there is no other, and its distance is infinity. To close a road, leave it out with `allowingTraversal` or a filtered view.

Sums are rounded, so two routes that cost the same on paper can differ in the last digit. Use whole numbers, such as cents or meters, when ties matter. Costs must be comparable, which rules out `.nan`.

## Counts and running totals

Some queries add up something other than the cost of a result:

- Prim, Kruskal and Borůvka round the sum of finite `Float` and `Double` weights once, after all components contribute. A tree with link weights `-0x1p54`, `1` and `0x1p54` weighs one in any selection order. A final total outside the floating-point range can be infinite.
- `shortestPathCount(from:to:)` returns `nil` if the count does not fit the integer type you ask for.
- ``PathSumIndex`` stores the total from the root to every vertex. Each of those totals has to fit, even if the sums you ask for are small.
- Minimum-cost flow keeps the full integer cost between augmentations. If an intermediate total is too large or too small, the `iterationCompleted` event reports the nearest representable bound. Later shipments can bring the total back into range.
- For finite `Float` and `Double` amounts and unit costs, successive shortest paths rounds the sum of shipment costs when it reports it. A running cost can reach infinity and later return to a finite value when a credit cancels a charge. It compares the full path prices, including credits for undoing earlier shipments. For example, a path priced at `[0x1p54, 1, -0x1p54]` costs one, so a direct edge priced at `0.5` wins. Individual residual capacities still use the supplied numeric type.
- `verify` throws ``VerificationError/overflow`` if it cannot add up the capacities of a flow.
- `.timeDependentDijkstra` leaves the arithmetic to your `arrival` closure. Return `nil` for a connection that cannot be taken.
