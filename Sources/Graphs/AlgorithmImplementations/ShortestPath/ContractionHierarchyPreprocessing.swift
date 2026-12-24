#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    /// A preprocessing structure for fast repeated shortest-path queries using Contraction Hierarchies.
    ///
    /// Build once with `prepare(graph:weight:vertexRank:)`, then query many times with
    /// `shortestPath(from:to:)`. Preparation reads the vertex list and each outgoing row
    /// once. Queries use the captured edges and costs. Rebuild when either changes.
    ///
    /// - Complexity: O(V + E + S) retained space for S shortcuts. Preparation time
    ///   depends on the contraction order and the witness searches it requires.
    ///   If floating-point sums may round, checking weak components adds
    ///   O((V + E) α(V)) time and O(V) auxiliary space.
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

            @inlinable
            init(target: Vertex, weight: Weight, via: Vertex) {
                self.target = target
                self.weight = weight
                self.via = via
            }
        }

        /// A shortcut as seen from the destination side (used in backward CH query).
        @usableFromInline
        struct IncomingShortcut {
            /// The source vertex this shortcut originates from.
            @usableFromInline let source: Vertex
            /// The total weight of the path this shortcut represents.
            @usableFromInline let weight: Weight
            /// The contracted vertex this shortcut bypasses.
            @usableFromInline let via: Vertex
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
        @usableFromInline
        struct Input {
            @usableFromInline
            struct Arc {
                @usableFromInline let source: Vertex
                @usableFromInline let target: Vertex
                @usableFromInline let edge: Edge
                @usableFromInline let cost: Weight
            }

            @usableFromInline let cancellation = GraphCancellation(G.self)
            let vertices: [Vertex]
            // nil means every source needs forward search. An empty set
            // keeps the common exact case free of per-vertex storage.
            @usableFromInline private(set) var forwardSources: Set<Vertex>? = []

            @inlinable
            func requiresForward(from source: Vertex) -> Bool {
                forwardSources?.contains(source) ?? true
            }

            private struct RouteBound {
                var total = Cost<Weight>.finite(.zero)
                var precision = ReverseSumPrecision()

                mutating func include(_ cost: Weight) {
                    guard !precision.requiresForward else { return }
                    total = total.addingNonnegative(cost)
                    precision.record(cost, total: total)
                }
            }

            @usableFromInline private(set) var arcs: [Arc] = []
            @usableFromInline private(set) var outgoing: [Vertex: [Int]] = [:]
            @usableFromInline private(set) var incoming: [Vertex: [Int]] = [:]

            fileprivate init() {
                vertices = []
            }

            init(graph: G, weight: CostDefinition<G, EdgeWeight>, estimatedRows: Int = 0) {
                vertices = cancellation.collected(graph.vertices())
                // Reuse the snapshot's size hint without reading any graph row twice.
                outgoing.reserveCapacity(estimatedRows)
                incoming.reserveCapacity(estimatedRows)
                // The sum of all nonnegative arcs bounds every simple route.
                // If each partial sum up to that bound is representable, neither
                // shortcut construction nor a backward search can change its cost.
                var bound = Weight.self is any FloatingPoint.Type ? RouteBound() : nil
                for source in vertices {
                    guard !cancellation.hasRunOut else { break }
                    graph.forEachDestination(from: source, cancellation: cancellation) { edge, target in
                        guard source != target, !cancellation.hasRunOut else { return }
                        let cost = weight.costToExplore(edge, graph).distance
                        guard !cancellation.hasRunOut else { return }
                        bound?.include(cost)
                        let index = arcs.count
                        arcs.append(Arc(source: source, target: target, edge: edge, cost: cost))
                        outgoing[source, default: []].append(index)
                        incoming[target, default: []].append(index)
                    }
                }
                if bound?.precision.requiresForward == true {
                    forwardSources = sourcesRequiringForwardSearch()
                }
            }

            // A simple route stays inside one weak component. Refine the
            // global bound only when it failed, using captured incidences.
            private func sourcesRequiringForwardSearch() -> Set<Vertex>? {
                var indices = [Vertex: Int](minimumCapacity: vertices.count)
                for (i, vertex) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { return nil }
                    indices[vertex] = i
                }
                var components = DisjointSetForest(count: vertices.count)
                for arc in arcs {
                    guard !cancellation.hasRunOut, let u = indices[arc.source], let v = indices[arc.target] else { return nil }
                    components.join(u, v)
                    if components.numberOfComponents == 1 { return nil }
                }

                var bounds: [Int: RouteBound] = [:]
                for (i, vertex) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { return nil }
                    let root = components.root(of: i)
                    for index in outgoing[vertex, default: []] {
                        guard !cancellation.hasRunOut else { return nil }
                        bounds[root, default: RouteBound()].include(arcs[index].cost)
                    }
                }
                var sources: Set<Vertex> = []
                for (i, vertex) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { return nil }
                    if bounds[components.root(of: i)]?.precision.requiresForward == true {
                        sources.insert(vertex)
                    }
                }
                return sources
            }

            @inlinable
            func cheapestArc(from source: Vertex, to target: Vertex) -> Int? {
                var best: Int?
                guard !cancellation.hasRunOut else { return nil }
                for i in outgoing[source, default: []] {
                    guard !cancellation.hasRunOut else { return nil }
                    guard arcs[i].target == target, !cancellation.hasRunOut else { continue }
                    if best.map({ arcs[i].cost < arcs[$0].cost }) ?? true { best = i }
                }
                return cancellation.hasRunOut ? nil : best
            }
        }

        @usableFromInline let input: Input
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

        // The current task can change between preparation and a later query.
        // Never retain a partial set of rows or shortcut indexes after cancellation.
        @usableFromInline let isComplete: Bool

        init(
            input: Input,
            vertexLevel: [Vertex: Int],
            shortcuts: [Vertex: [Shortcut]],
            shortcutsByTarget: [Vertex: [IncomingShortcut]],
            shortcutLookup: [Pair<Vertex, Vertex>: Shortcut]
        ) {
            isComplete = !input.cancellation.hasRunOut
            self.input = isComplete ? input : Input()
            self.vertexLevel = isComplete ? vertexLevel : [:]
            self.shortcuts = isComplete ? shortcuts : [:]
            self.shortcutsByTarget = isComplete ? shortcutsByTarget : [:]
            self.shortcutLookup = isComplete ? shortcutLookup : [:]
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
        ///   - vertexLevel: Previously contracted vertices and their levels. Skip these vertices.
        ///   - maxCost: Prune any path costing more than this.
        ///   - hopLimit: Maximum number of edges to traverse.
        ///   - input: The original incidences and costs.
        ///   - additionalEdges: Shortcuts added so far (keyed by source vertex).
        /// - Returns: A dictionary mapping each reachable target to its cost from `source`.
        static func witnessSearch(
            from source: Vertex,
            to targets: some Collection<Vertex>,
            excluding excluded: Vertex,
            vertexLevel: [Vertex: Int] = [:],
            maxCost: Weight,
            hopLimit: Int,
            in input: Input,
            additionalEdges: [Vertex: [Shortcut]]
        ) -> [Vertex: Weight] {
            let cancellation = input.cancellation
            guard !cancellation.hasRunOut, !targets.isEmpty else { return [:] }

            var fewestHops: [Vertex: Int] = [:]
            var queue = Heap<WitnessItem>()
            queue.insert(WitnessItem(cost: Weight.zero, vertex: source, hops: 0))
            var found: [Vertex: Weight] = [:]

            while !cancellation.hasRunOut, let item = queue.popMin() {
                let v = item.vertex
                let d = item.cost

                guard !cancellation.hasRunOut, v != excluded, vertexLevel[v] == nil else { continue }
                // The queue visits prefixes in cost order. A later one can still
                // improve a witness if it leaves more hops for the suffix.
                guard !cancellation.hasRunOut, d <= maxCost, !cancellation.hasRunOut, item.hops < fewestHops[v, default: .max] else { continue }
                fewestHops[v] = item.hops

                guard !cancellation.hasRunOut else { return [:] }
                if targets.contains(v) && found[v] == nil {
                    found[v] = d
                    if found.count == targets.count { break }
                }

                guard item.hops < hopLimit else { continue }

                let hops = item.hops + 1
                func enqueue(_ next: Vertex, cost: @autoclosure () -> Weight) {
                    guard next != excluded, vertexLevel[next] == nil, hops < fewestHops[next, default: .max], !cancellation.hasRunOut,
                        case .finite(let total) = Cost.finite(d).addingNonnegative(cost()), !cancellation.hasRunOut, total <= maxCost, !cancellation.hasRunOut
                    else { return }
                    queue.insert(.init(cost: total, vertex: next, hops: hops))
                }
                cancellation.forEach(input.outgoing[v, default: []]) { index in
                    let arc = input.arcs[index]
                    enqueue(arc.target, cost: arc.cost)
                }
                cancellation.forEach(additionalEdges[v, default: []]) { shortcut in
                    enqueue(shortcut.target, cost: shortcut.weight)
                }
            }

            return cancellation.hasRunOut ? [:] : found
        }

        // MARK: - Preprocessing Internals

        // A shortcut and its witness bound must both fit in the distance type.
        private static func shortcutCosts(
            from source: Vertex,
            incoming: Weight,
            successors: [Vertex: Weight],
            cancellation: GraphCancellation
        ) -> (costs: [Vertex: Weight], maximum: Weight)? {
            var costs: [Vertex: Weight] = [:]
            var maximum: Weight?
            cancellation.forEach(successors) { target, outgoing in
                guard target != source, !cancellation.hasRunOut,
                    case .finite(let cost) = Cost.finite(incoming).addingNonnegative(outgoing),
                    !cancellation.hasRunOut
                else { return }
                if maximum.map({ $0 < cost }) ?? true { maximum = cost }
                guard !cancellation.hasRunOut else { return }
                costs[target] = cost
            }
            guard !cancellation.hasRunOut, let maximum else { return nil }
            return (costs, maximum)
        }

        /// Mutable only while choosing the contraction order and adding shortcuts.
        struct Preparation {
            let input: Input
            var shortcuts: [Vertex: [Shortcut]] = [:]
            var shortcutsByTarget: [Vertex: [IncomingShortcut]] = [:]
            var shortcutLookup: [Pair<Vertex, Vertex>: Shortcut] = [:]
            var vertexLevel: [Vertex: Int] = [:]

            // The queue may have an old score. Defer a vertex whose importance
            // increased, leaving both the order and all shortcut indexes untouched.
            @discardableResult
            mutating func contract(_ vertex: Vertex, ifImportanceAtMost limit: Int = .max) -> ImportanceEntry? {
                var pending: [(source: Vertex, shortcut: Shortcut)] = []
                let importance = evaluateContraction(of: vertex) { source, shortcut in
                    pending.append((source, shortcut))
                }
                guard !input.cancellation.hasRunOut else { return nil }
                guard importance <= limit else { return ImportanceEntry(importance: importance, vertex: vertex) }

                // No witness search for this vertex can see another candidate from the same batch.
                for (source, shortcut) in pending {
                    guard !input.cancellation.hasRunOut else { return nil }
                    let key = Pair(source, shortcut.target)
                    if let existing = shortcutLookup[key], !input.cancellation.hasRunOut, existing.weight <= shortcut.weight { continue }
                    guard !input.cancellation.hasRunOut else { return nil }
                    shortcuts[source, default: []].append(shortcut)
                    shortcutLookup[key] = shortcut
                    shortcutsByTarget[shortcut.target, default: []].append(IncomingShortcut(source: source, weight: shortcut.weight, via: vertex))
                }
                guard !input.cancellation.hasRunOut else { return nil }
                vertexLevel[vertex] = vertexLevel.count
                return nil
            }

            // Importance is the number of shortcuts minus the number of edges removed.
            // Initial queue scoring counts candidates without retaining them.
            // At contraction time, keep the same candidates for insertion.
            func evaluateContraction(of v: Vertex, requiredShortcut: (Vertex, Shortcut) -> Void = { _, _ in }) -> Int {
                let cancellation = input.cancellation
                func record(_ neighbor: Vertex, _ cost: Weight, in costs: inout [Vertex: Weight]) {
                    guard vertexLevel[neighbor] == nil, !cancellation.hasRunOut else { return }
                    if let previous = costs[neighbor] {
                        guard !cancellation.hasRunOut, cost < previous else { return }
                    }
                    guard !cancellation.hasRunOut else { return }
                    costs[neighbor] = cost
                }

                var predMap: [Vertex: Weight] = [:]
                cancellation.forEach(input.incoming[v, default: []]) { index in
                    let arc = input.arcs[index]
                    record(arc.source, arc.cost, in: &predMap)
                }
                cancellation.forEach(shortcutsByTarget[v, default: []]) { shortcut in
                    record(shortcut.source, shortcut.weight, in: &predMap)
                }

                var succMap: [Vertex: Weight] = [:]
                cancellation.forEach(input.outgoing[v, default: []]) { index in
                    let arc = input.arcs[index]
                    record(arc.target, arc.cost, in: &succMap)
                }
                cancellation.forEach(shortcuts[v, default: []]) { shortcut in
                    record(shortcut.target, shortcut.weight, in: &succMap)
                }

                var shortcutsAdded = 0
                cancellation.forEach(predMap) { u, uvWeight in
                    guard
                        let (candidates, maxCost) = shortcutCosts(
                            from: u,
                            incoming: uvWeight,
                            successors: succMap,
                            cancellation: cancellation
                        )
                    else { return }
                    // The dictionary keys already support membership checks.
                    // Avoid rehashing a full target set before the first witness.
                    let witnesses = witnessSearch(
                        from: u,
                        to: candidates.keys,
                        excluding: v,
                        vertexLevel: vertexLevel,
                        maxCost: maxCost,
                        hopLimit: 5,
                        in: input,
                        additionalEdges: shortcuts
                    )
                    cancellation.forEach(candidates) { w, shortcutCost in
                        let witnessed = witnesses[w].map { $0 <= shortcutCost } ?? false
                        guard !witnessed, !cancellation.hasRunOut else { return }
                        shortcutsAdded += 1
                        requiredShortcut(u, Shortcut(target: w, weight: shortcutCost, via: v))
                    }
                }

                let edgesRemoved = predMap.count + succMap.count
                return shortcutsAdded - edgesRemoved
            }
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
        /// - Returns: A hierarchy for repeated queries. If preparation was cancelled,
        ///   queries return `nil` even when issued later from another task.
        public static func prepare(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((Vertex) -> Int)? = nil
        ) -> ContractionHierarchy<G, EdgeWeight> {
            prepare(input: Input(graph: graph, weight: weight), vertexRank: vertexRank)
        }

        static func prepare(input: Input, vertexRank: ((Vertex) -> Int)?) -> Self {
            var preparation = Preparation(input: input)

            if let vertexRank {
                // User-provided order: contract in ascending rank
                var ranked: [(vertex: Vertex, rank: Int)] = []
                for vertex in input.vertices {
                    guard !input.cancellation.hasRunOut else { break }
                    ranked.append((vertex, vertexRank(vertex)))
                }
                for (v, _) in input.cancellation.sorted(ranked, by: { $0.rank < $1.rank }) {
                    if input.cancellation.hasRunOut { break }
                    preparation.contract(v)
                }
            } else {
                // Automatic: priority queue with lazy importance re-evaluation
                var queue = Heap<ImportanceEntry>()
                for v in input.vertices {
                    guard !input.cancellation.hasRunOut else { break }
                    let imp = preparation.evaluateContraction(of: v)
                    guard !input.cancellation.hasRunOut else { break }
                    queue.insert(ImportanceEntry(importance: imp, vertex: v))
                }

                while !input.cancellation.hasRunOut, let entry = queue.popMin() {
                    guard preparation.vertexLevel[entry.vertex] == nil else { continue }
                    if let deferred = preparation.contract(entry.vertex, ifImportanceAtMost: entry.importance) {
                        queue.insert(deferred)
                    }
                }
            }

            return ContractionHierarchy(
                input: input,
                vertexLevel: preparation.vertexLevel,
                shortcuts: preparation.shortcuts,
                shortcutsByTarget: preparation.shortcutsByTarget,
                shortcutLookup: preparation.shortcutLookup
            )
        }
    }

#endif
