#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    /// A preprocessing structure for fast repeated shortest-path queries using Contraction Hierarchies.
    ///
    /// Build once with `prepare(graph:weight:vertexRank:)`, then query many times with
    /// `shortestPath(from:to:)`. Queries are typically orders of magnitude faster than Dijkstra
    /// on large sparse graphs (road networks, transit networks).
    ///
    /// - Complexity: Preprocessing O((V + E) log V) amortized; query O(k log k) where k << V.
    public struct ContractionHierarchy<
        G: IncidenceGraph & BidirectionalGraph & VertexListGraph,
        EdgeWeight: NonnegativeWeight
    >
    where G.VertexDescriptor: Hashable {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        public typealias Vertex = G.VertexDescriptor
        public typealias Edge = G.EdgeDescriptor

        // MARK: - Nested Types

        /// A virtual edge added during preprocessing, bypassing one or more contracted vertices.
        ///
        /// Each shortcut represents a shortest path through a contracted vertex. The `via` property
        /// stores the bypassed vertex, enabling recursive path unpacking into original edges.
        public struct Shortcut {
            /// The destination vertex of this shortcut.
            public let target: Vertex
            /// The total weight of the path this shortcut represents.
            public let weight: Weight
            /// The contracted vertex this shortcut bypasses (used for path unpacking).
            public let via: Vertex
        }

        /// A shortcut as seen from the destination side (used in backward CH query).
        @usableFromInline
        struct IncomingShortcut {
            /// The source vertex this shortcut originates from.
            let source: Vertex
            /// The total weight of the path this shortcut represents.
            let weight: Weight
            /// The contracted vertex this shortcut bypasses.
            let via: Vertex
        }

        /// A priority queue item used during witness search.
        struct WitnessItem: Comparable {
            let cost: Weight
            let vertex: Vertex
            let hops: Int
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.cost < rhs.cost }
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.cost == rhs.cost
            }
        }

        /// A priority queue item used during the automatic vertex ordering phase.
        struct ImportanceEntry: Comparable {
            let importance: Int
            let vertex: Vertex
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.importance < rhs.importance }
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.importance == rhs.importance
            }
        }

        // MARK: - Stored State

        /// The original graph, kept for edge traversal and weight lookups.
        @usableFromInline let graph: G
        /// The edge weight function over the original graph.
        @usableFromInline let weight: CostDefinition<G, EdgeWeight>
        /// Contraction order: higher level = more important = contracted later.
        /// All vertices appear as keys after preprocessing.
        @usableFromInline let vertexLevel: [Vertex: Int]
        /// Forward shortcuts keyed by source vertex, for fast query-time expansion.
        @usableFromInline let shortcuts: [Vertex: [Shortcut]]
        /// Backward shortcuts keyed by target vertex, for the backward CH query.
        @usableFromInline let shortcutsByTarget: [Vertex: [IncomingShortcut]]
        /// Shortcut lookup by (source, target) pair for O(1) path unpacking.
        /// Stores the minimum-weight shortcut for each (source, target) pair.
        @usableFromInline let shortcutLookup: [Pair<Vertex, Vertex>: Shortcut]

        // MARK: - Internal Init

        @usableFromInline
        init(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexLevel: [Vertex: Int],
            shortcuts: [Vertex: [Shortcut]],
            shortcutsByTarget: [Vertex: [IncomingShortcut]],
            shortcutLookup: [Pair<Vertex, Vertex>: Shortcut]
        ) {
            self.graph = graph
            self.weight = weight
            self.vertexLevel = vertexLevel
            self.shortcuts = shortcuts
            self.shortcutsByTarget = shortcutsByTarget
            self.shortcutLookup = shortcutLookup
        }

        // MARK: - Internal Helpers

        /// Recovers a least-cost original edge when parallel edges share endpoints.
        func cheapestOriginalEdge(from u: Vertex, to v: Vertex) -> Edge? {
            var best: (edge: Edge, cost: Weight)?
            for edge in graph.outgoingEdges(of: u) where graph.destination(of: edge) == v {
                let cost = weight.costToExplore(edge, graph).distance
                if best.map({ cost < $0.cost }) ?? true {
                    best = (edge, cost)
                }
            }
            return best?.edge
        }

        // MARK: - Witness Search

        /// Runs a cost- and hop-limited Dijkstra from `source`, skipping `excluded`,
        /// to find the shortest paths to each vertex in `targets`.
        ///
        /// Used during preprocessing to check whether a potential shortcut is necessary:
        /// if a witness path (cost ≤ `maxCost`) exists from source to a target without
        /// going through the vertex being contracted, no shortcut is needed.
        ///
        /// - Parameters:
        ///   - source: Start vertex of the search.
        ///   - targets: The set of destination vertices to reach.
        ///   - excluded: The vertex currently being contracted — never relaxed through.
        ///   - maxCost: Prune any path costing more than this.
        ///   - hopLimit: Maximum number of edges to traverse.
        ///   - graph: The original graph.
        ///   - weight: Edge weight function.
        ///   - additionalEdges: Shortcuts added so far (keyed by source vertex).
        /// - Returns: A dictionary mapping each reachable target to its cost from `source`.
        @usableFromInline
        static func witnessSearch(
            from source: Vertex,
            to targets: Set<Vertex>,
            excluding excluded: Vertex,
            contractedVertices: Set<Vertex> = [],
            maxCost: Weight,
            hopLimit: Int,
            in graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            additionalEdges: [Vertex: [Shortcut]]
        ) -> [Vertex: Weight] {
            guard !targets.isEmpty else { return [:] }

            var distances: [Vertex: Weight] = [source: Weight.zero]
            var queue = PriorityQueue<WitnessItem>()
            queue.enqueue(WitnessItem(cost: Weight.zero, vertex: source, hops: 0))
            var found: [Vertex: Weight] = [:]

            while let item = queue.dequeue() {
                let v = item.vertex
                let d = item.cost

                guard v != excluded, !contractedVertices.contains(v) else { continue }
                // Skip if a better path to v was already settled
                if let existing = distances[v], d > existing { continue }
                // Prune if cost exceeds budget
                guard d <= maxCost else { continue }

                if targets.contains(v) && found[v] == nil {
                    found[v] = d
                    if found.count == targets.count { break }
                }

                guard item.hops < hopLimit else { continue }

                // Explore original outgoing edges
                for e in graph.outgoingEdges(of: v) {
                    guard let neighbor = graph.destination(of: e), neighbor != excluded else { continue }
                    let edgeCost = weight.costToExplore(e, graph).distance
                    guard case .finite(let newCost) = Cost.finite(d).addingNonnegative(edgeCost) else { continue }
                    guard newCost <= maxCost else { continue }
                    if distances[neighbor].map({ newCost < $0 }) ?? true {
                        distances[neighbor] = newCost
                        queue.enqueue(WitnessItem(cost: newCost, vertex: neighbor, hops: item.hops + 1))
                    }
                }

                // Explore shortcuts added so far
                for sc in additionalEdges[v, default: []] {
                    guard sc.target != excluded else { continue }
                    guard case .finite(let newCost) = Cost.finite(d).addingNonnegative(sc.weight) else { continue }
                    guard newCost <= maxCost else { continue }
                    if distances[sc.target].map({ newCost < $0 }) ?? true {
                        distances[sc.target] = newCost
                        queue.enqueue(WitnessItem(cost: newCost, vertex: sc.target, hops: item.hops + 1))
                    }
                }
            }

            return found
        }

        // MARK: - Preprocessing Internals

        /// Contracts vertex `v`: adds shortcut edges between all uncontracted predecessor/successor
        /// pairs of `v` whenever contracting `v` would destroy a unique shortest path.
        ///
        /// - Parameters:
        ///   - v: The vertex to contract.
        ///   - graph: The original graph.
        ///   - weight: Edge weight function.
        ///   - contractedVertices: The set of vertices already contracted (excluded from searches).
        ///   - shortcuts: Accumulated forward shortcuts (mutated in place).
        ///   - shortcutsByTarget: Accumulated backward shortcuts (mutated in place).
        ///   - shortcutLookup: (source, target) → best Shortcut map (mutated in place).
        @usableFromInline
        static func contractVertex(
            _ v: Vertex,
            in graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            contractedVertices: Set<Vertex>,
            shortcuts: inout [Vertex: [Shortcut]],
            shortcutsByTarget: inout [Vertex: [IncomingShortcut]],
            shortcutLookup: inout [Pair<Vertex, Vertex>: Shortcut]
        ) {
            // Build minimum-weight predecessor map (original edges + incoming shortcuts)
            var predMap: [Vertex: Weight] = [:]
            for e in graph.incomingEdges(of: v) {
                guard let u = graph.source(of: e), u != v, !contractedVertices.contains(u) else { continue }
                let w = weight.costToExplore(e, graph).distance
                predMap[u] = predMap[u].map { Swift.min($0, w) } ?? w
            }
            for sc in shortcutsByTarget[v, default: []] {
                guard !contractedVertices.contains(sc.source) else { continue }
                predMap[sc.source] = predMap[sc.source].map { Swift.min($0, sc.weight) } ?? sc.weight
            }

            // Build minimum-weight successor map (original edges + outgoing shortcuts)
            var succMap: [Vertex: Weight] = [:]
            for e in graph.outgoingEdges(of: v) {
                guard let w = graph.destination(of: e), w != v, !contractedVertices.contains(w) else { continue }
                let wt = weight.costToExplore(e, graph).distance
                succMap[w] = succMap[w].map { Swift.min($0, wt) } ?? wt
            }
            for sc in shortcuts[v, default: []] {
                guard !contractedVertices.contains(sc.target) else { continue }
                succMap[sc.target] = succMap[sc.target].map { Swift.min($0, sc.weight) } ?? sc.weight
            }

            var pending: [(source: Vertex, shortcut: Shortcut)] = []
            // Witnesses must survive removal of v in the remaining graph.
            for (u, uvWeight) in predMap {
                let candidates = shortcutCosts(from: u, incoming: uvWeight, successors: succMap)
                guard let maxCost = candidates.values.max() else { continue }
                let witnesses = witnessSearch(
                    from: u,
                    to: Set(candidates.keys),
                    excluding: v,
                    contractedVertices: contractedVertices,
                    maxCost: maxCost,
                    hopLimit: 5,
                    in: graph,
                    weight: weight,
                    additionalEdges: shortcuts
                )

                for (w, shortcutCost) in candidates {
                    let witnessed = witnesses[w].map { $0 <= shortcutCost } ?? false
                    guard !witnessed else { continue }

                    let key = Pair(u, w)
                    // Only add if better than any existing shortcut for this (u, w) pair
                    if let existing = shortcutLookup[key], existing.weight <= shortcutCost { continue }

                    pending.append((u, Shortcut(target: w, weight: shortcutCost, via: v)))
                }
            }

            for (source, sc) in pending {
                shortcuts[source, default: []].append(sc)
                shortcutLookup[Pair(source, sc.target)] = sc
                shortcutsByTarget[sc.target, default: []].append(IncomingShortcut(source: source, weight: sc.weight, via: v))
            }
        }

        // A shortcut and its witness bound must both fit in the distance type.
        private static func shortcutCosts(from source: Vertex, incoming: Weight, successors: [Vertex: Weight]) -> [Vertex: Weight] {
            var costs: [Vertex: Weight] = [:]
            for (target, outgoing) in successors where target != source {
                if case .finite(let cost) = Cost.finite(incoming).addingNonnegative(outgoing) {
                    costs[target] = cost
                }
            }
            return costs
        }

        /// Estimates the importance of contracting vertex `v` using the edge-difference heuristic.
        ///
        /// Lower importance = should be contracted sooner.
        /// `importance = shortcuts_that_would_be_added − (in_degree + out_degree)` among uncontracted neighbors.
        @usableFromInline
        static func computeImportance(
            of v: Vertex,
            in graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            contractedVertices: Set<Vertex>,
            shortcuts: [Vertex: [Shortcut]],
            shortcutsByTarget: [Vertex: [IncomingShortcut]]
        ) -> Int {
            var predMap: [Vertex: Weight] = [:]
            for e in graph.incomingEdges(of: v) {
                guard let u = graph.source(of: e), u != v, !contractedVertices.contains(u) else { continue }
                let w = weight.costToExplore(e, graph).distance
                predMap[u] = predMap[u].map { Swift.min($0, w) } ?? w
            }
            for sc in shortcutsByTarget[v, default: []] {
                guard !contractedVertices.contains(sc.source) else { continue }
                predMap[sc.source] = predMap[sc.source].map { Swift.min($0, sc.weight) } ?? sc.weight
            }

            var succMap: [Vertex: Weight] = [:]
            for e in graph.outgoingEdges(of: v) {
                guard let w = graph.destination(of: e), w != v, !contractedVertices.contains(w) else { continue }
                let wt = weight.costToExplore(e, graph).distance
                succMap[w] = succMap[w].map { Swift.min($0, wt) } ?? wt
            }
            for sc in shortcuts[v, default: []] {
                guard !contractedVertices.contains(sc.target) else { continue }
                succMap[sc.target] = succMap[sc.target].map { Swift.min($0, sc.weight) } ?? sc.weight
            }

            var shortcutsAdded = 0
            for (u, uvWeight) in predMap {
                let candidates = shortcutCosts(from: u, incoming: uvWeight, successors: succMap)
                guard let maxCost = candidates.values.max() else { continue }
                let witnesses = witnessSearch(
                    from: u,
                    to: Set(candidates.keys),
                    excluding: v,
                    contractedVertices: contractedVertices,
                    maxCost: maxCost,
                    hopLimit: 5,
                    in: graph,
                    weight: weight,
                    additionalEdges: shortcuts
                )
                for (w, shortcutCost) in candidates {
                    let witnessed = witnesses[w].map { $0 <= shortcutCost } ?? false
                    if !witnessed { shortcutsAdded += 1 }
                }
            }

            let edgesRemoved = predMap.count + succMap.count
            return shortcutsAdded - edgesRemoved
        }

        // MARK: - Public Factory

        /// Preprocesses `graph` into a `ContractionHierarchy` for fast repeated shortest-path queries.
        ///
        /// - Parameters:
        ///   - graph: The graph to preprocess. Must be bidirectional and support vertex enumeration.
        ///   - weight: Edge weight function. All weights must be non-negative.
        ///   - vertexRank: Optional override for vertex contraction order. When `nil`, the
        ///     edge-difference heuristic determines order automatically. When provided, vertices
        ///     are contracted in ascending rank order (lowest rank first).
        /// - Returns: A `ContractionHierarchy` ready for repeated `shortestPath` queries.
        public static func prepare(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((Vertex) -> Int)? = nil
        ) -> ContractionHierarchy<G, EdgeWeight> {
            var contractedVertices: Set<Vertex> = []
            var shortcuts: [Vertex: [Shortcut]] = [:]
            var shortcutsByTarget: [Vertex: [IncomingShortcut]] = [:]
            var shortcutLookup: [Pair<Vertex, Vertex>: Shortcut] = [:]
            var vertexLevel: [Vertex: Int] = [:]
            var level = 0

            if let vertexRank {
                // User-provided order: contract in ascending rank
                let ordered = graph.vertices().sorted { vertexRank($0) < vertexRank($1) }
                for v in ordered {
                    if graph.hasRunOut { break }
                    contractVertex(
                        v,
                        in: graph,
                        weight: weight,
                        contractedVertices: contractedVertices,
                        shortcuts: &shortcuts,
                        shortcutsByTarget: &shortcutsByTarget,
                        shortcutLookup: &shortcutLookup
                    )
                    contractedVertices.insert(v)
                    vertexLevel[v] = level
                    level += 1
                }
            } else {
                // Automatic: priority queue with lazy importance re-evaluation
                var queue = PriorityQueue<ImportanceEntry>()
                for v in graph.vertices() {
                    let imp = computeImportance(
                        of: v,
                        in: graph,
                        weight: weight,
                        contractedVertices: contractedVertices,
                        shortcuts: shortcuts,
                        shortcutsByTarget: shortcutsByTarget
                    )
                    queue.enqueue(ImportanceEntry(importance: imp, vertex: v))
                }

                while !graph.hasRunOut, let entry = queue.dequeue() {
                    let v = entry.vertex
                    guard !contractedVertices.contains(v) else { continue }

                    // Lazy re-evaluation: recompute and re-insert if importance increased
                    let currentImp = computeImportance(
                        of: v,
                        in: graph,
                        weight: weight,
                        contractedVertices: contractedVertices,
                        shortcuts: shortcuts,
                        shortcutsByTarget: shortcutsByTarget
                    )
                    if currentImp > entry.importance {
                        queue.enqueue(ImportanceEntry(importance: currentImp, vertex: v))
                        continue
                    }

                    contractVertex(
                        v,
                        in: graph,
                        weight: weight,
                        contractedVertices: contractedVertices,
                        shortcuts: &shortcuts,
                        shortcutsByTarget: &shortcutsByTarget,
                        shortcutLookup: &shortcutLookup
                    )
                    contractedVertices.insert(v)
                    vertexLevel[v] = level
                    level += 1
                }
            }

            return ContractionHierarchy(
                graph: graph,
                weight: weight,
                vertexLevel: vertexLevel,
                shortcuts: shortcuts,
                shortcutsByTarget: shortcutsByTarget,
                shortcutLookup: shortcutLookup
            )
        }
    }

#endif
