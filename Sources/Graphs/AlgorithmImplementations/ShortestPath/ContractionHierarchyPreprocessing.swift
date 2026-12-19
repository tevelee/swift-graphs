#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    /// A preprocessing structure for fast repeated shortest-path queries using Contraction Hierarchies.
    ///
    /// Build once with `prepare(graph:weight:vertexRank:)`, then query many times with
    /// `shortestPath(from:to:)`. Preparation reads the vertex list and each outgoing row
    /// once. Queries use the captured edges and costs. Rebuild when either changes.
    ///
    /// - Complexity: O(V + E + S) retained space for S shortcuts. Preparation time
    ///   depends on the contraction order and the witness searches it requires.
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

        // A row stores offsets into a single arc array. Both directions use
        // the same occurrence even when descriptors have no hash or equality.
        struct Input {
            struct Arc {
                let source: Vertex
                let target: Vertex
                let edge: Edge
                let cost: Weight
            }

            let cancellation = GraphCancellation(G.self)
            let vertices: [Vertex]
            private(set) var arcs: [Arc] = []
            private(set) var outgoing: [Vertex: [Int]] = [:]
            private(set) var incoming: [Vertex: [Int]] = [:]

            init(graph: G, weight: CostDefinition<G, EdgeWeight>) {
                vertices = cancellation.collected(graph.vertices())
                for source in vertices {
                    guard !cancellation.hasRunOut else { break }
                    graph.forEachDestination(from: source, cancellation: cancellation) { edge, target in
                        guard source != target, !cancellation.hasRunOut else { return }
                        let cost = weight.costToExplore(edge, graph).distance
                        guard !cancellation.hasRunOut else { return }
                        let index = arcs.count
                        arcs.append(Arc(source: source, target: target, edge: edge, cost: cost))
                        outgoing[source, default: []].append(index)
                        incoming[target, default: []].append(index)
                    }
                }
            }

            func cheapestArc(from source: Vertex, to target: Vertex) -> Int? {
                var best: Int?
                for i in outgoing[source, default: []] where arcs[i].target == target {
                    if best.map({ arcs[i].cost < arcs[$0].cost }) ?? true { best = i }
                }
                return best
            }
        }

        let input: Input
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
        ///   - contractedVertices: Previously contracted vertices that the search must skip.
        ///   - maxCost: Prune any path costing more than this.
        ///   - hopLimit: Maximum number of edges to traverse.
        ///   - input: The original incidences and costs.
        ///   - additionalEdges: Shortcuts added so far (keyed by source vertex).
        /// - Returns: A dictionary mapping each reachable target to its cost from `source`.
        static func witnessSearch(
            from source: Vertex,
            to targets: Set<Vertex>,
            excluding excluded: Vertex,
            contractedVertices: Set<Vertex> = [],
            maxCost: Weight,
            hopLimit: Int,
            in input: Input,
            additionalEdges: [Vertex: [Shortcut]]
        ) -> [Vertex: Weight] {
            guard !targets.isEmpty else { return [:] }

            var fewestHops: [Vertex: Int] = [:]
            var queue = PriorityQueue<WitnessItem>()
            queue.enqueue(WitnessItem(cost: Weight.zero, vertex: source, hops: 0))
            var found: [Vertex: Weight] = [:]

            while !input.cancellation.hasRunOut, let item = queue.dequeue() {
                let v = item.vertex
                let d = item.cost

                guard v != excluded, !contractedVertices.contains(v) else { continue }
                // The queue visits prefixes in cost order. A later one can still
                // improve a witness if it leaves more hops for the suffix.
                guard d <= maxCost, item.hops < fewestHops[v, default: .max] else { continue }
                fewestHops[v] = item.hops

                if targets.contains(v) && found[v] == nil {
                    found[v] = d
                    if found.count == targets.count { break }
                }

                guard item.hops < hopLimit else { continue }

                let hops = item.hops + 1
                func enqueue(_ next: Vertex, cost: @autoclosure () -> Weight) {
                    guard next != excluded, !contractedVertices.contains(next), hops < fewestHops[next, default: .max],
                        case .finite(let total) = Cost.finite(d).addingNonnegative(cost()), total <= maxCost
                    else { return }
                    queue.enqueue(.init(cost: total, vertex: next, hops: hops))
                }
                for index in input.outgoing[v, default: []] {
                    let arc = input.arcs[index]
                    enqueue(arc.target, cost: arc.cost)
                }
                for shortcut in additionalEdges[v, default: []] {
                    enqueue(shortcut.target, cost: shortcut.weight)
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
        ///   - input: The original incidences and costs.
        ///   - contractedVertices: The set of vertices already contracted (excluded from searches).
        ///   - shortcuts: Accumulated forward shortcuts (mutated in place).
        ///   - shortcutsByTarget: Accumulated backward shortcuts (mutated in place).
        ///   - shortcutLookup: (source, target) → best Shortcut map (mutated in place).
        static func contractVertex(
            _ v: Vertex,
            in input: Input,
            contractedVertices: Set<Vertex>,
            shortcuts: inout [Vertex: [Shortcut]],
            shortcutsByTarget: inout [Vertex: [IncomingShortcut]],
            shortcutLookup: inout [Pair<Vertex, Vertex>: Shortcut]
        ) {
            // All witnesses must be searched before any new shortcuts are visible.
            var pending: [(source: Vertex, shortcut: Shortcut)] = []
            _ = evaluateContraction(
                of: v,
                in: input,
                contractedVertices: contractedVertices,
                shortcuts: shortcuts,
                shortcutsByTarget: shortcutsByTarget
            ) { source, shortcut in
                if let existing = shortcutLookup[Pair(source, shortcut.target)], existing.weight <= shortcut.weight { return }
                pending.append((source, shortcut))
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

        /// Reports each necessary shortcut and returns the edge difference for contracting `v`.
        ///
        /// Lower importance = should be contracted sooner.
        /// `importance = shortcuts_that_would_be_added − (in_degree + out_degree)` among uncontracted neighbors.
        static func evaluateContraction(
            of v: Vertex,
            in input: Input,
            contractedVertices: Set<Vertex>,
            shortcuts: [Vertex: [Shortcut]],
            shortcutsByTarget: [Vertex: [IncomingShortcut]],
            requiredShortcut: (Vertex, Shortcut) -> Void = { _, _ in }
        ) -> Int {
            var predMap: [Vertex: Weight] = [:]
            for index in input.incoming[v, default: []] {
                let arc = input.arcs[index]
                guard !contractedVertices.contains(arc.source) else { continue }
                predMap[arc.source] = min(predMap[arc.source] ?? arc.cost, arc.cost)
            }
            for sc in shortcutsByTarget[v, default: []] {
                guard !contractedVertices.contains(sc.source) else { continue }
                predMap[sc.source] = predMap[sc.source].map { Swift.min($0, sc.weight) } ?? sc.weight
            }

            var succMap: [Vertex: Weight] = [:]
            for index in input.outgoing[v, default: []] {
                let arc = input.arcs[index]
                guard !contractedVertices.contains(arc.target) else { continue }
                succMap[arc.target] = min(succMap[arc.target] ?? arc.cost, arc.cost)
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
                    in: input,
                    additionalEdges: shortcuts
                )
                for (w, shortcutCost) in candidates {
                    let witnessed = witnesses[w].map { $0 <= shortcutCost } ?? false
                    guard !witnessed else { continue }
                    shortcutsAdded += 1
                    requiredShortcut(u, Shortcut(target: w, weight: shortcutCost, via: v))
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
        ///   - weight: Nonnegative cost evaluated once per outgoing incidence except self-loops.
        ///   - vertexRank: Optional rank evaluated once per vertex. When `nil`, the
        ///     edge-difference heuristic determines order automatically. When provided, vertices
        ///     are contracted in ascending rank order (lowest rank first).
        /// - Returns: A `ContractionHierarchy` ready for repeated `shortestPath` queries.
        public static func prepare(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((Vertex) -> Int)? = nil
        ) -> ContractionHierarchy<G, EdgeWeight> {
            let input = Input(graph: graph, weight: weight)
            var contractedVertices: Set<Vertex> = []
            var shortcuts: [Vertex: [Shortcut]] = [:]
            var shortcutsByTarget: [Vertex: [IncomingShortcut]] = [:]
            var shortcutLookup: [Pair<Vertex, Vertex>: Shortcut] = [:]
            var vertexLevel: [Vertex: Int] = [:]
            var level = 0

            if let vertexRank {
                // User-provided order: contract in ascending rank
                var ranked: [(vertex: Vertex, rank: Int)] = []
                for vertex in input.vertices {
                    guard !input.cancellation.hasRunOut else { break }
                    ranked.append((vertex, vertexRank(vertex)))
                }
                for (v, _) in input.cancellation.sorted(ranked, by: { $0.rank < $1.rank }) {
                    if input.cancellation.hasRunOut { break }
                    contractVertex(
                        v,
                        in: input,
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
                for v in input.vertices {
                    guard !input.cancellation.hasRunOut else { break }
                    let imp = evaluateContraction(
                        of: v,
                        in: input,
                        contractedVertices: contractedVertices,
                        shortcuts: shortcuts,
                        shortcutsByTarget: shortcutsByTarget
                    )
                    queue.enqueue(ImportanceEntry(importance: imp, vertex: v))
                }

                while !input.cancellation.hasRunOut, let entry = queue.dequeue() {
                    let v = entry.vertex
                    guard !contractedVertices.contains(v) else { continue }

                    // Lazy re-evaluation: recompute and re-insert if importance increased
                    let currentImp = evaluateContraction(
                        of: v,
                        in: input,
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
                        in: input,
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
                input: input,
                vertexLevel: vertexLevel,
                shortcuts: shortcuts,
                shortcutsByTarget: shortcutsByTarget,
                shortcutLookup: shortcutLookup
            )
        }
    }

#endif
