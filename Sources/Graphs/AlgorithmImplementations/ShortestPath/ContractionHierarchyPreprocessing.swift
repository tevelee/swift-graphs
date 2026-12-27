#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    /// A preprocessing structure for fast repeated shortest-path queries using Contraction Hierarchies.
    ///
    /// Build once with `prepare(graph:weight:vertexRank:)`, then query many times with
    /// `shortestPath(from:to:)`. Preparation reads the vertex list once and captures
    /// each distinct vertex’s outgoing row once. Queries use the captured edges and costs. Rebuild when either changes.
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

        /// The vertices of the original graph.
        public typealias Vertex = G.VertexDescriptor
        /// The edges of the original graph.
        public typealias Edge = G.EdgeDescriptor

        // MARK: - Nested Types

        /// A virtual edge added during preprocessing, bypassing one or more contracted vertices.
        ///
        /// Each shortcut represents a shortest path through a contracted vertex. The `via` property
        /// stores the bypassed vertex, enabling recursive path unpacking into original edges.
        @usableFromInline struct Shortcut {
            /// The destination vertex of this shortcut.
            @usableFromInline let target: Vertex
            /// The total weight of the path this shortcut represents.
            @usableFromInline let weight: Weight
            /// The contracted vertex this shortcut bypasses (used for path unpacking).
            @usableFromInline let via: Vertex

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

            @inlinable
            init(source: Vertex, weight: Weight, via: Vertex) {
                self.source = source
                self.weight = weight
                self.via = via
            }
        }

        /// A priority queue item used during the automatic vertex ordering phase.
        @usableFromInline
        struct ImportanceEntry: Comparable {
            @usableFromInline let importance: Int
            @usableFromInline let vertex: Vertex

            @inlinable
            init(importance: Int, vertex: Vertex) {
                self.importance = importance
                self.vertex = vertex
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.importance < rhs.importance }
            @inlinable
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

                @inlinable
                init(source: Vertex, target: Vertex, edge: Edge, cost: Weight) {
                    self.source = source
                    self.target = target
                    self.edge = edge
                    self.cost = cost
                }
            }

            @usableFromInline let cancellation = GraphCancellation(G.self)
            @usableFromInline let vertices: [Vertex]
            // nil means every source needs forward search. An empty set
            // keeps the common exact case free of per-vertex storage.
            @usableFromInline var forwardSources: Set<Vertex>? = []

            @inlinable
            func requiresForward(from source: Vertex) -> Bool {
                forwardSources?.contains(source) ?? true
            }

            @usableFromInline
            struct RouteBound {
                @usableFromInline var total = Cost<Weight>.finite(.zero)
                @usableFromInline var precision = ReverseSumPrecision()

                @inlinable init() {}

                @inlinable
                mutating func include(_ cost: Weight) {
                    guard !precision.requiresForward else { return }
                    total = total.addingNonnegative(cost)
                    precision.record(cost, total: total)
                }
            }

            @usableFromInline var arcs: [Arc] = []
            @usableFromInline var outgoing: [Vertex: [Int]] = [:]
            @usableFromInline var incoming: [Vertex: [Int]] = [:]

            @inlinable
            init() {
                vertices = []
            }

            @inlinable
            init(graph: G, weight: CostDefinition<G, EdgeWeight>, estimatedRows: Int = 0) {
                vertices = graph.vertexIndex().descriptors.elements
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
            @inlinable
            func sourcesRequiringForwardSearch() -> Set<Vertex>? {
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

        @inlinable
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

        // MARK: - Preprocessing Internals

        /// Mutable only while choosing the contraction order and adding shortcuts.
        ///
        /// Vertices are dense indices here. The rows hold the arcs and shortcuts between vertices
        /// that are not contracted yet, so a search skips everything that can no longer matter.
        @usableFromInline
        struct Preparation {
            @usableFromInline
            typealias Link = (neighbor: Int, cost: Weight)

            @usableFromInline let input: Input
            @usableFromInline var shortcuts: [Vertex: [Shortcut]] = [:]
            @usableFromInline var shortcutsByTarget: [Vertex: [IncomingShortcut]] = [:]
            @usableFromInline var shortcutLookup: [Pair<Vertex, Vertex>: Shortcut] = [:]
            @usableFromInline var vertexLevel: [Vertex: Int] = [:]

            @usableFromInline var vertices: [Vertex] = []
            @usableFromInline var indices: [Vertex: Int] = [:]
            @usableFromInline var contracted: [Bool] = []
            // An outgoing row holds each neighbor once, with its lowest cost. An
            // incoming row can repeat one, and drops the repeats when it is read.
            @usableFromInline var outgoing: [[Link]] = []
            @usableFromInline var incoming: [[Link]] = []
            // Contracting a neighbor only flags the row. The next read removes the neighbor.
            @usableFromInline var hasContractedTargets: [Bool] = []
            // The outgoing rows in ascending order of cost, for witness searches. The next search sorts an outdated row.
            @usableFromInline var ascending: [[Link]] = []
            @usableFromInline var isAscending: [Bool] = []

            // A slot is valid only with the current stamp, so a new stamp clears them all.
            @usableFromInline var stamp = 0
            @usableFromInline var slots: [(stamp: Int, position: Int)] = []
            @usableFromInline var labels: [(stamp: Int, hops: Int, cost: Weight)] = []

            @inlinable
            init(input: Input) {
                self.input = input
                indices.reserveCapacity(input.vertices.count)
                for vertex in input.vertices {
                    guard !input.cancellation.hasRunOut else { return }
                    _ = index(of: vertex)
                }
                // Arcs with the same source are adjacent.
                var current: (vertex: Vertex, index: Int)?
                for arc in input.arcs {
                    guard !input.cancellation.hasRunOut else { return }
                    let source: Int
                    if let current, current.vertex == arc.source {
                        source = current.index
                    } else {
                        source = index(of: arc.source)
                        current = (arc.source, source)
                        openOutgoingRow(of: source)
                    }
                    let target = index(of: arc.target)
                    link(source, to: target, cost: arc.cost)
                }
            }

            /// Finds a vertex. An edge can lead to one that the graph does not list.
            @inlinable
            mutating func index(of vertex: Vertex) -> Int {
                if let index = indices[vertex] { return index }
                let index = vertices.count
                indices[vertex] = index
                vertices.append(vertex)
                contracted.append(false)
                outgoing.append([])
                incoming.append([])
                hasContractedTargets.append(false)
                ascending.append([])
                isAscending.append(false)
                slots.append((0, 0))
                labels.append((0, 0, .zero))
                return index
            }

            // Record where each target sits, so that `link` finds it without a scan.
            @inlinable
            mutating func openOutgoingRow(of source: Int) {
                stamp += 1
                for (position, link) in outgoing[source].enumerated() { slots[link.neighbor] = (stamp, position) }
            }

            // The outgoing row must be the last one opened.
            @inlinable
            mutating func link(_ source: Int, to target: Int, cost: Weight) {
                if slots[target].stamp != stamp {
                    slots[target] = (stamp, outgoing[source].count)
                    outgoing[source].append((target, cost))
                } else if cost < outgoing[source][slots[target].position].cost {
                    outgoing[source][slots[target].position].cost = cost
                } else {
                    return
                }
                incoming[target].append((source, cost))
                isAscending[source] = false
            }

            @inlinable
            mutating func dropContractedTargets(of vertex: Int) {
                guard hasContractedTargets[vertex] else { return }
                hasContractedTargets[vertex] = false
                outgoing[vertex].removeAll { contracted[$0.neighbor] }
                if isAscending[vertex] { ascending[vertex].removeAll { contracted[$0.neighbor] } }
            }

            @inlinable
            mutating func sortTargets(of vertex: Int) {
                dropContractedTargets(of: vertex)
                guard !isAscending[vertex] else { return }
                isAscending[vertex] = true
                ascending[vertex] = input.cancellation.sorted(outgoing[vertex]) { $0.cost < $1.cost }
            }

            // Keep the lowest cost from each source that is not contracted yet.
            @inlinable
            mutating func tidyIncomingRow(of vertex: Int) {
                stamp += 1
                var row: [Link] = []
                row.reserveCapacity(incoming[vertex].count)
                for link in incoming[vertex] where !contracted[link.neighbor] {
                    if slots[link.neighbor].stamp != stamp {
                        slots[link.neighbor] = (stamp, row.count)
                        row.append(link)
                    } else if link.cost < row[slots[link.neighbor].position].cost {
                        row[slots[link.neighbor].position].cost = link.cost
                    }
                }
                incoming[vertex] = row
            }

            // The queue may have an old score. Defer a vertex whose importance
            // increased, leaving both the order and all shortcut indexes untouched.
            @discardableResult
            @inlinable
            mutating func contract(_ vertex: Vertex, ifImportanceAtMost limit: Int = .max) -> ImportanceEntry? {
                let middle = index(of: vertex)
                var pending: [(source: Int, target: Int, cost: Weight)] = []
                let importance = evaluateContraction(of: middle) { source, target, cost in
                    pending.append((source, target, cost))
                }
                guard !input.cancellation.hasRunOut else { return nil }
                guard importance <= limit else { return ImportanceEntry(importance: importance, vertex: vertex) }

                // No witness search for this vertex can see another candidate from the same batch.
                // Candidates with the same source are adjacent.
                var current: Int?
                for (source, target, cost) in pending {
                    guard !input.cancellation.hasRunOut else { return nil }
                    if current != source {
                        current = source
                        openOutgoingRow(of: source)
                    }
                    let shortcut = Shortcut(target: vertices[target], weight: cost, via: vertex)
                    let key = Pair(vertices[source], shortcut.target)
                    if let existing = shortcutLookup[key], !input.cancellation.hasRunOut, existing.weight <= cost { continue }
                    guard !input.cancellation.hasRunOut else { return nil }
                    shortcuts[key.first, default: []].append(shortcut)
                    shortcutLookup[key] = shortcut
                    shortcutsByTarget[shortcut.target, default: []].append(IncomingShortcut(source: key.first, weight: cost, via: vertex))
                    link(source, to: target, cost: cost)
                }
                guard !input.cancellation.hasRunOut else { return nil }
                vertexLevel[vertex] = vertexLevel.count
                contracted[middle] = true
                for (source, _) in incoming[middle] { hasContractedTargets[source] = true }
                return nil
            }

            // Importance is the number of shortcuts minus the number of edges removed.
            // Initial queue scoring counts candidates without retaining them.
            @inlinable
            mutating func evaluateContraction(of vertex: Vertex) -> Int {
                evaluateContraction(of: index(of: vertex)) { _, _, _ in }
            }

            // At contraction time, keep the same candidates for insertion.
            @inlinable
            mutating func evaluateContraction(of middle: Int, requiredShortcut: (Int, Int, Weight) -> Void) -> Int {
                let cancellation = input.cancellation
                dropContractedTargets(of: middle)
                tidyIncomingRow(of: middle)
                let sources = incoming[middle]
                let successors = outgoing[middle]

                var shortcutsAdded = 0
                var targets: [Link] = []
                targets.reserveCapacity(successors.count)
                for (source, sourceCost) in sources {
                    guard !cancellation.hasRunOut else { break }
                    targets.removeAll(keepingCapacity: true)
                    var maxCost: Weight?
                    // A shortcut and its witness bound must both fit in the distance type.
                    for (target, targetCost) in successors where target != source {
                        guard !cancellation.hasRunOut else { return 0 }
                        guard case .finite(let cost) = Cost.finite(sourceCost).addingNonnegative(targetCost) else { continue }
                        if maxCost.map({ $0 < cost }) ?? true { maxCost = cost }
                        targets.append((target, cost))
                    }
                    guard let maxCost else { continue }
                    dropContractedTargets(of: source)
                    if outgoing[source].count == 1, outgoing[source][0].neighbor == middle {
                        // The source leads nowhere else, so no other route can replace a shortcut.
                        for (target, cost) in targets { requiredShortcut(source, target, cost) }
                        shortcutsAdded += targets.count
                        continue
                    }
                    let isWitnessed = witnessSearch(from: source, to: targets, excluding: middle, maxCost: maxCost, hopLimit: 5)
                    guard !cancellation.hasRunOut else { break }
                    for (position, (target, cost)) in targets.enumerated() where !isWitnessed[position] {
                        shortcutsAdded += 1
                        requiredShortcut(source, target, cost)
                    }
                }

                let edgesRemoved = sources.count + successors.count
                return shortcutsAdded - edgesRemoved
            }

            // MARK: - Witness Search

            /// Checks which targets a route can reach within their cost without passing through
            /// `excluded` or a contracted vertex. Such a witness makes a shortcut unnecessary.
            ///
            /// The search grows one hop at a time. A vertex is expanded again only when more hops
            /// reach it at a lower cost, so the cheapest route within the hop limit always counts.
            ///
            /// - Parameters:
            ///   - source: Start vertex of the search.
            ///   - targets: The distinct destination vertices, each with the highest cost of a witness.
            ///   - excluded: The vertex currently being contracted.
            ///   - maxCost: The highest cost of a target.
            ///   - hopLimit: Maximum number of edges to traverse.
            /// - Returns: Whether each target has a witness, in the order of `targets`.
            @inlinable
            mutating func witnessSearch(
                from source: Int,
                to targets: [Link],
                excluding excluded: Int,
                maxCost: Weight,
                hopLimit: Int
            ) -> [Bool] {
                let cancellation = input.cancellation
                var isWitnessed = [Bool](repeating: false, count: targets.count)
                var missing = targets.count
                var limit = maxCost
                stamp += 1
                for (position, target) in targets.enumerated() { slots[target.neighbor] = (stamp, position) }
                labels[source] = (stamp, 0, .zero)
                var frontier: [Link] = [(source, .zero)]
                var reached: [Int] = []

                for hops in 1 ..< max(hopLimit, 1) {
                    for (vertex, prefix) in frontier {
                        sortTargets(of: vertex)
                        for (next, cost) in ascending[vertex] {
                            guard !cancellation.hasRunOut else { return isWitnessed }
                            guard case .finite(let total) = Cost.finite(prefix).addingNonnegative(cost), total <= limit else { break }
                            if next == excluded { continue }
                            let isLabeled = labels[next].stamp == stamp
                            guard !isLabeled || total < labels[next].cost else { continue }
                            if !isLabeled || labels[next].hops != hops { reached.append(next) }
                            labels[next] = (stamp, hops, total)

                            let (slotStamp, position) = slots[next]
                            guard slotStamp == stamp, !isWitnessed[position], total <= targets[position].cost else { continue }
                            isWitnessed[position] = true
                            missing -= 1
                            if missing == 0 { return isWitnessed }
                            // Only the targets that still need a witness limit the search.
                            guard targets[position].cost == limit else { continue }
                            limit = .zero
                            for (position, target) in targets.enumerated() where !isWitnessed[position] {
                                guard !cancellation.hasRunOut else { return isWitnessed }
                                if limit < target.cost { limit = target.cost }
                            }
                        }
                    }
                    frontier.removeAll(keepingCapacity: true)
                    for vertex in reached { frontier.append((vertex, labels[vertex].cost)) }
                    reached.removeAll(keepingCapacity: true)
                }

                // The last hop has to end at a target, so look for it from there.
                for (position, target) in targets.enumerated() where !isWitnessed[position] {
                    for (previous, cost) in incoming[target.neighbor] where labels[previous].stamp == stamp {
                        guard !cancellation.hasRunOut else { return isWitnessed }
                        guard case .finite(let total) = Cost.finite(labels[previous].cost).addingNonnegative(cost), total <= target.cost else { continue }
                        isWitnessed[position] = true
                        break
                    }
                }
                return isWitnessed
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
        @inlinable
        public static func prepare(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((Vertex) -> Int)? = nil
        ) -> ContractionHierarchy<G, EdgeWeight> {
            prepare(input: Input(graph: graph, weight: weight), vertexRank: vertexRank)
        }

        @inlinable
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

    extension ContractionHierarchy.Shortcut: Sendable where G.VertexDescriptor: Sendable, EdgeWeight.Distance: Sendable {}
    extension ContractionHierarchy.IncomingShortcut: Sendable where G.VertexDescriptor: Sendable, EdgeWeight.Distance: Sendable {}
    extension ContractionHierarchy.Input.Arc: Sendable where G.VertexDescriptor: Sendable, G.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}
    extension ContractionHierarchy.Input: Sendable where G.VertexDescriptor: Sendable, G.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}

    /// Tasks can share one hierarchy. It keeps the costs it read, not the closure that supplied them.
    extension ContractionHierarchy: Sendable where G.VertexDescriptor: Sendable, G.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}

#endif
