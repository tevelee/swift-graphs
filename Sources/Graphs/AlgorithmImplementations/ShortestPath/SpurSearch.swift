#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    /// Finds the cheapest routes from the vertices of earlier paths to one destination, for ``Yen``.
    ///
    /// The searches share the edges and costs that they read. They also share a region around the source
    /// where the cost of the rest of each route is known, so later searches go almost straight to the destination.
    ///
    /// The region holds every vertex closer to the source than its radius. A route that leaves it costs at least
    /// the radius, so the known costs are lower bounds for all routes. The region only grows by as many vertices as
    /// the searches have expanded without its help. That keeps the extra work in proportion and also suits infinite graphs.
    @usableFromInline
    struct SpurSearch<G: IncidenceGraph, EdgeWeight: NonnegativeWeight>
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        @usableFromInline typealias Vertex = G.VertexDescriptor
        @usableFromInline typealias Edge = G.EdgeDescriptor
        @usableFromInline typealias Weight = EdgeWeight.Distance

        @usableFromInline
        struct Item: Comparable {
            /// The least that a complete route through the vertex can cost.
            @usableFromInline let bound: Weight
            @usableFromInline let distance: Weight
            @usableFromInline let vertex: Int
            /// Whether the bound includes the known cost to the destination.
            @usableFromInline let isGuided: Bool

            @inlinable
            init(bound: Weight, distance: Weight, vertex: Int, isGuided: Bool) {
                self.bound = bound
                self.distance = distance
                self.vertex = vertex
                self.isGuided = isGuided
            }

            @inlinable static func == (lhs: Self, rhs: Self) -> Bool { !(lhs < rhs) && !(rhs < lhs) }

            // Among equal bounds, follow known costs first and start with the vertex closest to the destination.
            // Other vertices leave the queue in the order of their distance, so that none is expanded twice.
            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                if lhs.bound != rhs.bound { return lhs.bound < rhs.bound }
                if lhs.isGuided != rhs.isGuided { return lhs.isGuided }
                return lhs.isGuided ? rhs.distance < lhs.distance : lhs.distance < rhs.distance
            }
        }

        @usableFromInline let graph: G
        @usableFromInline let weight: CostDefinition<G, EdgeWeight>
        @usableFromInline let rows: SearchRows<G>?
        @usableFromInline let cancellation = GraphCancellation(G.self)

        // Vertices are dense indices from the moment that a search first reaches them.
        @usableFromInline var indices: [Vertex: Int] = [:]
        @usableFromInline var vertices: [Vertex] = []
        /// The arcs of the rows read so far, one row after another.
        /// An arc has no cost until a search needs it.
        @usableFromInline var arcs: [(edge: Edge, target: Int, cost: Weight?)] = []
        // A prefix can need a price before its row is expanded. Share these reads with the spur searches.
        @usableFromInline var prices: [Edge: Weight] = [:]
        @usableFromInline var rowBounds: [Range<Int>?] = []
        @usableFromInline var destination = 0

        // A label is valid only with the current stamp, so a new stamp clears them all.
        @usableFromInline var stamp = 0
        @usableFromInline var labels: [(stamp: Int, distance: Weight, arrival: (source: Int, arc: Int)?)] = []
        /// The vertices that a route may not visit again.
        @usableFromInline var isClosed: [Bool] = []

        /// The number of vertices that the searches have expanded without a known cost to the destination.
        @usableFromInline var unguidedExpansions = 0
        @usableFromInline var region: [Int] = []
        @usableFromInline var isInRegion: [Bool] = []
        /// The known distance from the source, and to the destination without leaving the region.
        @usableFromInline var distances: [Weight?] = []
        @usableFromInline var remaining: [Weight?] = []
        @usableFromInline var frontier = Heap<Item>()
        /// Every vertex outside of the region is at least this far from the source. `nil` if there are none.
        @usableFromInline var radius: Weight? = .zero

        @inlinable
        init(from source: Vertex, to destination: Vertex, in graph: G, weight: CostDefinition<G, EdgeWeight>, rows: SearchRows<G>?) {
            self.graph = graph
            self.weight = weight
            self.rows = rows
            let start = index(of: source)
            self.destination = index(of: destination)
            distances[start] = .zero
            frontier.insert(Item(bound: .zero, distance: .zero, vertex: start, isGuided: false))
        }

        @inlinable
        mutating func index(of vertex: Vertex) -> Int {
            if let index = indices[vertex] { return index }
            let index = vertices.count
            indices[vertex] = index
            vertices.append(vertex)
            rowBounds.append(nil)
            labels.append((0, .zero, nil))
            isClosed.append(false)
            isInRegion.append(false)
            distances.append(nil)
            remaining.append(nil)
            return index
        }

        /// Reads the outgoing edges of a vertex once and returns their positions in `arcs`.
        @inlinable
        mutating func row(of index: Int) -> Range<Int> {
            if let row = rowBounds[index] { return row }
            let start = arcs.count
            if let rows, SearchRows<G>.needsReplay {
                read(rows.edges(of: vertices[index], in: graph, cancellation: cancellation))
            } else {
                read(graph.outgoingEdges(of: vertices[index]))
            }
            let row = start ..< arcs.count
            rowBounds[index] = row
            return row
        }

        @inlinable
        mutating func read(_ edges: some Sequence<Edge>) {
            for edge in edges {
                guard !cancellation.hasRunOut else { return }
                guard let target = graph.destination(of: edge), !cancellation.hasRunOut else { continue }
                arcs.append((edge, index(of: target), nil))
            }
        }

        @inlinable
        mutating func price(of edge: Edge) -> Weight {
            if let price = prices[edge] { return price }
            let price = weight.costToExplore(edge, graph).distance
            if !cancellation.hasRunOut { prices[edge] = price }
            return price
        }

        /// Adds the cost of an arc to a distance. `nil` if the sum overflows or the task was cancelled.
        @inlinable
        mutating func extend(_ distance: Weight, by arc: Int) -> Weight? {
            guard !cancellation.hasRunOut else { return nil }
            let cost = arcs[arc].cost ?? price(of: arcs[arc].edge)
            guard !cancellation.hasRunOut else { return nil }
            arcs[arc].cost = cost
            guard case .finite(let total) = Cost.finite(distance).addingNonnegative(cost), !cancellation.hasRunOut else { return nil }
            return total
        }

        // MARK: - Spur Searches

        /// Finds the cheapest route from `start` that skips closed vertices and the excluded first edges.
        ///
        /// Costs add up in travel order from `distance`, the way they do along the complete path.
        @inlinable
        mutating func route(
            from start: Vertex,
            at distance: Weight,
            excluding excluded: Set<Edge>
        ) -> (cost: Weight, steps: [(vertex: Vertex, edge: Edge)])? {
            growRegion()
            let start = index(of: start)
            var queue = Heap<Item>()
            stamp += 1
            labels[start] = (stamp, distance, nil)
            if let first = item(for: start, at: distance) { queue.insert(first) }

            while !cancellation.hasRunOut, let item = queue.popMin() {
                let vertex = item.vertex
                guard labels[vertex].distance == item.distance, !cancellation.hasRunOut else { continue }
                if vertex == destination {
                    var steps: [(vertex: Vertex, edge: Edge)] = []
                    var current = vertex
                    while let (source, arc) = labels[current].arrival {
                        steps.append((vertices[current], arcs[arc].edge))
                        current = source
                    }
                    steps.reverse()
                    return (item.distance, steps)
                }
                if !item.isGuided { unguidedExpansions += 1 }
                for position in row(of: vertex) {
                    let target = arcs[position].target
                    guard !isClosed[target], vertex != start || !excluded.contains(arcs[position].edge) else { continue }
                    guard let total = extend(item.distance, by: position) else { continue }
                    guard labels[target].stamp != stamp || total < labels[target].distance, !cancellation.hasRunOut else { continue }
                    labels[target] = (stamp, total, (vertex, position))
                    if let next = self.item(for: target, at: total) { queue.insert(next) }
                }
            }
            return nil
        }

        /// Returns `nil` if no route from the vertex reaches the destination.
        @inlinable
        func item(for vertex: Int, at distance: Weight) -> Item? {
            if vertex == destination { return Item(bound: distance, distance: distance, vertex: vertex, isGuided: true) }
            let outside = radius.map { max($0, distance) }
            if let rest = remaining[vertex] {
                guard case .finite(let total) = Cost.finite(distance).addingNonnegative(rest),
                    let bound = ReverseSumPrecision.lowerBound(for: total, additions: region.count)
                else { return Item(bound: distance, distance: distance, vertex: vertex, isGuided: false) }
                if outside.map({ bound <= $0 }) ?? true { return Item(bound: bound, distance: distance, vertex: vertex, isGuided: true) }
            }
            return outside.map { Item(bound: $0, distance: distance, vertex: vertex, isGuided: false) }
        }

        // MARK: - Region

        @inlinable
        mutating func growRegion() {
            guard radius != nil, unguidedExpansions > 0, unguidedExpansions >= 2 * region.count else { return }
            while region.count < unguidedExpansions, !cancellation.hasRunOut, let item = frontier.popMin() {
                let vertex = item.vertex
                guard !isInRegion[vertex] else { continue }
                isInRegion[vertex] = true
                region.append(vertex)
                // No route continues past the destination.
                guard vertex != destination else { continue }
                // Arcs back into the region need a cost too, because the search from the destination follows them.
                for position in row(of: vertex) {
                    let target = arcs[position].target
                    guard let total = extend(item.distance, by: position), !isInRegion[target] else { continue }
                    guard distances[target].map({ total < $0 }) ?? true, !cancellation.hasRunOut else { continue }
                    distances[target] = total
                    frontier.insert(Item(bound: total, distance: total, vertex: target, isGuided: false))
                }
            }
            while let next = frontier.min, isInRegion[next.vertex] { frontier.removeMin() }
            radius = frontier.min?.distance
            measureRemainingCosts()
        }

        /// Searches from the destination against the edges inside the region.
        @inlinable
        mutating func measureRemainingCosts() {
            guard isInRegion[destination] else { return }
            var ends = [Int](repeating: 0, count: vertices.count + 1)
            // The row of the destination stays unread.
            for source in region {
                guard let row = rowBounds[source], !cancellation.hasRunOut else { continue }
                for arc in arcs[row] where isInRegion[arc.target] { ends[arc.target + 1] += 1 }
            }
            for index in ends.indices.dropFirst() { ends[index] += ends[index - 1] }
            var incoming = [(source: Int, cost: Weight)](repeating: (0, .zero), count: ends[vertices.count])
            var next = ends
            for source in region {
                guard let row = rowBounds[source], !cancellation.hasRunOut else { continue }
                for arc in arcs[row] where isInRegion[arc.target] {
                    guard let cost = arc.cost else { continue }
                    incoming[next[arc.target]] = (source, cost)
                    next[arc.target] += 1
                }
            }

            for vertex in region { remaining[vertex] = nil }
            remaining[destination] = .zero
            var queue = Heap<Item>()
            queue.insert(Item(bound: .zero, distance: .zero, vertex: destination, isGuided: false))
            while !cancellation.hasRunOut, let item = queue.popMin() {
                guard remaining[item.vertex] == item.distance else { continue }
                for (source, cost) in incoming[ends[item.vertex] ..< ends[item.vertex + 1]] {
                    guard !cancellation.hasRunOut else { return }
                    guard case .finite(let total) = Cost.finite(item.distance).addingNonnegative(cost) else { continue }
                    guard remaining[source].map({ total < $0 }) ?? true, !cancellation.hasRunOut else { continue }
                    remaining[source] = total
                    queue.insert(Item(bound: total, distance: total, vertex: source, isGuided: false))
                }
            }
        }
    }
#endif
