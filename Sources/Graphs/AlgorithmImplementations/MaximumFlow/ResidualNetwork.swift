#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import OrderedCollections

    /// Each original edge owns two consecutive arcs. The backward capacity is
    /// exactly its current flow, even when the graph has parallel or opposite edges.
    /// An undirected edge counts as two original edges, one for each direction.
    @usableFromInline
    struct ResidualNetwork<Vertex: Hashable, Edge: Hashable, Flow: AdditiveArithmetic & Comparable> {
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline let vertices: [Vertex]
        @usableFromInline let listedVertexCount: Int
        @usableFromInline let source: Int
        @usableFromInline let sink: Int
        @usableFromInline let offsets: [Int]
        @usableFromInline let arcs: [Int]
        @usableFromInline let destination: [Int]
        @usableFromInline var isUndirected = false
        @usableFromInline let originals: [Edge]
        @usableFromInline var capacity: [Flow]
        // Keep extra storage only for arcs whose remaining capacity needs more than one word.
        @usableFromInline var precise: [Int: CompensatedSum<Flow>] = [:]
        @usableFromInline let floating = Flow.self is any BinaryFloatingPoint.Type

        @inlinable
        init<G: VertexListGraph & IncidenceGraph>(
            graph: G,
            source: Vertex,
            sink: Vertex,
            capacityCost: CostDefinition<G, Flow>
        ) where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            let cancellation = GraphCancellation(G.self)
            self.cancellation = cancellation
            // A filtered view can retain the vertex listing during its symmetry check.
            // Check before consuming it so a split pair leaves loops directed.
            let acceptLoop = graph.unusedUndirectedEdgeFilter()
            // One residual row per distinct vertex keeps the two sides of the cut disjoint.
            var vertices: OrderedSet<Vertex>
            if cancellation.enabled {
                let listing = cancellation.collected(graph.vertices())
                // Reserve both terminals too. Growing the table could rehash earlier vertices after cancellation.
                vertices = OrderedSet(minimumCapacity: listing.count + 2)
                for vertex in listing {
                    guard !cancellation.hasRunOut else { break }
                    vertices.append(vertex)
                }
            } else {
                vertices = UniqueElements(graph.vertices()).orderedSet
            }
            let listedCount = vertices.count

            // Include isolated terminals supplied by the caller without adding them to the listing.
            func position(of terminal: Vertex) -> Int? {
                guard !cancellation.hasRunOut else { return nil }
                return vertices.append(terminal).index
            }
            guard let start = position(of: source), let end = position(of: sink), !cancellation.hasRunOut else {
                // Keep both terminals addressable without any further hashing or comparisons.
                self.vertices = [source, sink]
                listedVertexCount = 0
                self.source = 0
                self.sink = 1
                offsets = [0, 0, 0]
                arcs = []
                destination = []
                originals = []
                capacity = []
                return
            }
            self.vertices = vertices.elements
            listedVertexCount = listedCount
            self.source = start
            self.sink = end
            var offsets = Array(repeating: 0, count: vertices.count + 1)
            var destination: [Int] = []
            var originals: [Edge] = []
            var capacity: [Flow] = []
            func add(_ edge: Edge, from: Int, to: Int) {
                offsets[from] += 1
                offsets[to] += 1
                destination.append(to)
                destination.append(from)
                originals.append(edge)
                capacity.append(capacityCost.costToExplore(edge, graph))
                capacity.append(.zero)
            }

            var symmetric = false
            // A listing preserves tie order and avoids scanning all edges for every vertex.
            func readList<List: EdgeListGraph>(_ list: List) {
                func read(_ edge: Edge) {
                    guard let a = graph.source(of: edge), !cancellation.hasRunOut, let from = vertices.firstIndex(of: a),
                        !cancellation.hasRunOut, let b = graph.destination(of: edge), !cancellation.hasRunOut,
                        let to = vertices.firstIndex(of: b), !cancellation.hasRunOut
                    else { return }
                    add(edge, from: from, to: to)
                }
                guard let visit = read as? (List.EdgeDescriptor) -> Void else { return readRows() }
                if acceptLoop != nil, let both = list.listedFlowOrientations() {
                    symmetric = true
                    cancellation.forEach(both, visit)
                } else {
                    cancellation.forEach(list.edges(), visit)
                }
            }

            func readRows() {
                // Rows already supply both directions. Pair only the two incidences of a loop.
                symmetric = acceptLoop != nil
                cancellation.forEach(vertices.prefix(listedCount).enumerated()) { from, vertex in
                    cancellation.forEach(graph.outgoingEdges(of: vertex)) { edge in
                        guard let b = graph.destination(of: edge), !cancellation.hasRunOut,
                            let to = vertices.firstIndex(of: b), !cancellation.hasRunOut
                        else { return }
                        if from == to, let acceptLoop, !acceptLoop(edge) { return }
                        guard !cancellation.hasRunOut else { return }
                        add(edge, from: from, to: to)
                    }
                }
            }
            if let list = graph as? any EdgeListGraph {
                readList(list)
            } else {
                readRows()
            }
            isUndirected = symmetric
            // Convert degree counts to row ends. Fill backwards so each end becomes
            // the start of its row, preserving edge order without rereading the graph.
            for index in 1 ..< offsets.count {
                guard !cancellation.hasRunOut else { break }
                offsets[index] += offsets[index - 1]
            }
            var arcs = Array(repeating: 0, count: cancellation.hasRunOut ? 0 : destination.count)
            func fill(_ selected: some Sequence<Int>) {
                for arc in selected {
                    guard !cancellation.hasRunOut else { break }
                    let vertex = destination[arc ^ 1]
                    offsets[vertex] -= 1
                    arcs[offsets[vertex]] = arc
                }
            }
            if !isUndirected {
                fill(arcs.indices.reversed())
            } else {
                // Backward arcs lead each row of an undirected graph. A search then takes flow back
                // before it sends any the other way, so no edge ever carries flow in both directions.
                fill(arcs.indices.reversed().lazy.filter { $0.isMultiple(of: 2) })
                fill(arcs.indices.reversed().lazy.filter { !$0.isMultiple(of: 2) })
            }
            // An interrupted prefix sum does not describe valid slices.
            self.offsets = cancellation.hasRunOut ? Array(repeating: 0, count: offsets.count) : offsets
            self.arcs = arcs
            self.destination = destination
            self.originals = originals
            self.capacity = capacity
        }

        @inlinable
        func outgoingArcs(of vertex: Int) -> ArraySlice<Int> {
            arcs[offsets[vertex] ..< offsets[vertex + 1]]
        }

        @inlinable
        @inline(__always)
        mutating func push(_ amount: Flow, through arc: Int) {
            if floating {
                adjust(arc, by: .zero - amount)
                adjust(arc ^ 1, by: amount)
            } else {
                capacity[arc] -= amount
                capacity[arc ^ 1] += amount
            }
        }

        @inlinable
        mutating func adjust(_ arc: Int, by change: Flow) {
            var sum: CompensatedSum<Flow>
            if !precise.isEmpty, let saved = precise.removeValue(forKey: arc) {
                sum = saved
            } else {
                let previous = capacity[arc]
                let next = previous + change
                if CompensatedSum.error(previous, change, sum: next) == .zero {
                    capacity[arc] = next
                    return
                }
                sum = CompensatedSum(previous)
            }
            sum += change
            capacity[arc] = sum.rounded()
            if !sum.low.isEmpty { precise[arc] = sum }
        }

        // Report the nearest value, but never push more than the exact residual.
        // Another augmentation can carry a remainder smaller than one ulp.
        @inlinable
        @inline(__always)
        func available(_ arc: Int) -> Flow {
            if !precise.isEmpty, let sum = precise[arc] {
                return sum.rounded(down: true)
            }
            return capacity[arc]
        }

        /// Follows parent arcs from the sink and returns the path in augmentation order.
        @inlinable
        func augmentingPath(parents: [Int]) -> (arcs: [Int], bottleneck: Flow)? {
            guard !cancellation.hasRunOut, parents[sink] >= 0 else { return nil }
            var arcs: [Int] = []
            var bottleneck = available(parents[sink])
            var vertex = sink
            while vertex != source {
                guard !cancellation.hasRunOut else { return nil }
                let arc = parents[vertex]
                arcs.append(arc)
                bottleneck = min(bottleneck, available(arc))
                vertex = destination[arc ^ 1]
            }
            arcs.reverse()
            return (arcs, bottleneck)
        }

        /// Whether the path found so far from the source to `vertex` already visits `other`.
        @inlinable
        func path(to vertex: Int, visits other: Int, parents: [Int]) -> Bool {
            var visited = vertex
            while visited != source {
                if visited == other { return true }
                visited = destination[parents[visited] ^ 1]
            }
            return other == source
        }

        @inlinable
        func forwardEdge(of arc: Int) -> Edge? {
            arc.isMultiple(of: 2) ? originals[arc / 2] : nil
        }

        @inlinable
        mutating func augment(_ path: [Int], by amount: Flow, updated: (_ original: Edge, _ flow: Flow, _ isForward: Bool) -> Void) {
            for arc in path {
                guard !cancellation.hasRunOut else { return }
                push(amount, through: arc)
                updated(originals[arc / 2], capacity[arc | 1], arc.isMultiple(of: 2))
            }
        }

        /// Each frame remembers the next arc to try when a descendant reaches a dead end.
        @usableFromInline
        func depthFirstParents(discovered: (Edge, Flow, Vertex, Int) -> Void) -> [Int] {
            var parent = Array(repeating: -1, count: vertices.count)
            parent[source] = -2
            var stack: [(vertex: Int, next: Int)] = [(source, offsets[source])]
            while let frame = stack.last, frame.vertex != sink, !cancellation.hasRunOut {
                guard frame.next < offsets[frame.vertex + 1] else {
                    stack.removeLast()
                    continue
                }
                stack[stack.count - 1].next += 1
                let arc = arcs[frame.next]
                let next = destination[arc]
                guard capacity[arc] > .zero, parent[next] == -1 else { continue }
                parent[next] = arc
                discovered(originals[arc / 2], capacity[arc], vertices[next], stack.count)
                stack.append((next, offsets[next]))
            }
            return parent
        }

        @inlinable
        func breadthFirstParents(discovered: (Edge, Flow, Vertex, Int) -> Void) -> [Int] {
            var parent = Array(repeating: -1, count: vertices.count)
            var queue = [source]
            var head = 0
            var level = 0
            var levelEnd = 1
            parent[source] = -2
            while head < queue.count, !cancellation.hasRunOut {
                let vertex = queue[head]
                if vertex == sink { break }
                for arc in outgoingArcs(of: vertex) {
                    guard !cancellation.hasRunOut else { return parent }
                    guard capacity[arc] > .zero else { continue }
                    let next = destination[arc]
                    guard parent[next] == -1 else { continue }
                    parent[next] = arc
                    queue.append(next)
                    discovered(originals[arc / 2], capacity[arc], vertices[next], level + 1)
                }
                head += 1
                if head == levelEnd {
                    level += 1
                    levelEnd = queue.count
                }
            }
            return parent
        }

        // Equal descriptors must have the same endpoints. The residual rows
        // already group arcs by source, so a single scratch row rules out
        // duplicates without hashing edges or reading the graph again.
        @inlinable
        func hasParallelEdges() -> Bool {
            guard !cancellation.hasRunOut else { return false }
            var lastSource = Array(repeating: -1, count: vertices.count)
            for source in vertices.indices {
                guard !cancellation.hasRunOut else { return false }
                for arc in outgoingArcs(of: source) {
                    guard !cancellation.hasRunOut else { return false }
                    guard arc.isMultiple(of: 2) else { continue }
                    let target = destination[arc]
                    if lastSource[target] == source { return true }
                    lastSource[target] = source
                }
            }
            return false
        }

        /// Shares augmentation, observation and residual updates across both path searches.
        @inlinable
        mutating func maximumFlow(
            depthFirst: Bool = false,
            searchStarted: () -> Void,
            discovered: (Edge, Flow, Vertex, Int) -> Void,
            pathFound: (([Edge], Flow) -> Void)?,
            updated: ((Edge, Flow) -> Void)?
        ) -> Flow {
            let cancellation = self.cancellation
            let aggregate = updated != nil && hasParallelEdges()
            // Keep each interruptible update from rehashing earlier descriptors.
            let count = aggregate && cancellation.enabled ? originals.count : 0
            var observed = FlowAssignments<Edge, Flow>(floating: floating, capacity: count)
            var total = CompensatedSum<Flow>()
            while !cancellation.hasRunOut {
                searchStarted()
                guard !cancellation.hasRunOut else { break }
                let parent = depthFirst ? depthFirstParents(discovered: discovered) : breadthFirstParents(discovered: discovered)
                guard let path = augmentingPath(parents: parent) else { return total.rounded() }
                pathFound?(path.arcs.map { originals[$0 / 2] }, path.bottleneck)
                augment(path.arcs, by: path.bottleneck) { edge, flow, forward in
                    guard let updated else { return }
                    let value = aggregate ? observed.record(path.bottleneck, forward: forward, on: edge) : flow
                    guard !cancellation.hasRunOut else { return }
                    updated(edge, value)
                }
                total += path.bottleneck
            }
            return total.rounded()
        }

        // A partly used occurrence can itself have a rounding error. Combine all
        // its parts with the other occurrences before rounding the descriptor total.
        @inlinable
        func collect(_ arc: Int, for edge: Edge, into assignments: inout FlowAssignments<Edge, Flow>) {
            guard assignments.floating else {
                assignments.direct[edge, default: .zero] += capacity[arc]
                return
            }
            func add(to total: inout CompensatedSum<Flow>) {
                if !precise.isEmpty, let exact = precise[arc] {
                    for part in exact.low { total += part }
                    total += exact.high
                } else {
                    total += capacity[arc]
                }
            }
            add(to: &assignments.totals[edge, default: .init()])
        }

        @inlinable
        func writeFlows(total: Flow, to flows: inout some MutablePropertyMap<Edge, Flow>) -> Flow {
            if floating && hasParallelEdges() {
                // A caller-owned map can retain only the rounded value.
                var assignments = FlowAssignments<Edge, Flow>(floating: true, capacity: originals.count)
                for (index, edge) in originals.enumerated() {
                    guard !cancellation.hasRunOut else { return .zero }
                    collect(2 * index + 1, for: edge, into: &assignments)
                }
                for (edge, sum) in assignments.totals {
                    guard !cancellation.hasRunOut else { return .zero }
                    flows[edge] = sum.rounded()
                }
                return cancellation.hasRunOut ? .zero : total
            }
            // The caller can supply a prepopulated map or a nonzero default.
            for edge in originals {
                guard !cancellation.hasRunOut else { return .zero }
                flows[edge] = .zero
            }
            for (index, edge) in originals.enumerated() {
                guard !cancellation.hasRunOut else { return .zero }
                let previous = flows[edge]
                guard !cancellation.hasRunOut else { return .zero }
                flows[edge] = previous + capacity[2 * index + 1]
            }
            // The final setter can cancel too, with no following edge to catch it.
            return cancellation.hasRunOut ? .zero : total
        }

        @inlinable
        func reachableFromSource() -> (vertices: [Bool], count: Int)? {
            var reachable = Array(repeating: false, count: vertices.count)
            var queue = [source]
            var head = 0
            reachable[source] = true
            while head < queue.count {
                for arc in outgoingArcs(of: queue[head]) {
                    guard !cancellation.hasRunOut else { return nil }
                    guard capacity[arc] > .zero else { continue }
                    let next = destination[arc]
                    if !reachable[next] {
                        reachable[next] = true
                        queue.append(next)
                    }
                }
                head += 1
            }
            return (reachable, queue.count)
        }

        @inlinable
        func result(total: Flow) -> MaximumFlowResult<Vertex, Edge, Flow> {
            // The cancellation scope discards this result. Avoid finishing the cut and flow maps.
            func interrupted() -> MaximumFlowResult<Vertex, Edge, Flow> {
                .init(flowValue: .zero, edgeFlows: [:], residualCapacities: [:], cutEdges: [], sourceSideVertices: [], sinkSideVertices: [])
            }
            guard !cancellation.hasRunOut else { return interrupted() }
            guard let (reachable, count) = reachableFromSource() else { return interrupted() }
            let aggregate = floating && hasParallelEdges()
            var flows = FlowAssignments<Edge, Flow>(floating: aggregate, capacity: originals.count)
            var residuals = FlowAssignments<Edge, Flow>(floating: aggregate, capacity: originals.count)
            var crossing: [Edge] = []
            var undirectedMembers: [Edge] = []
            for (index, edge) in originals.enumerated() {
                guard !cancellation.hasRunOut else { return interrupted() }
                let forward = 2 * index
                collect(forward + 1, for: edge, into: &flows)
                guard !cancellation.hasRunOut else { return interrupted() }
                collect(forward, for: edge, into: &residuals)
                // List each crossing toward the sink. Both incidences of an undirected
                // edge identify that crossing, and the original rows may be exhausted.
                let fromSourceSide = reachable[destination[forward + 1]]
                guard fromSourceSide != reachable[destination[forward]] else { continue }
                if fromSourceSide { crossing.append(edge) }
                if isUndirected { undirectedMembers.append(edge) }
            }
            // The input sequence may be exhausted. Only listed vertices belong on the sink side.
            var sourceSide = Set<Vertex>(minimumCapacity: count)
            var sinkSide = Set<Vertex>(minimumCapacity: max(0, listedVertexCount - count))
            for (index, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return interrupted() }
                if reachable[index] {
                    sourceSide.insert(vertex)
                } else if index < listedVertexCount {
                    sinkSide.insert(vertex)
                }
            }
            guard !cancellation.hasRunOut else { return interrupted() }
            let counts = cancellation.cutEdgeCounts(for: isUndirected ? undirectedMembers : crossing)
            guard !cancellation.hasRunOut else { return interrupted() }
            let cut = MinimumCutResult(cutWeight: total, partitionA: sourceSide, partitionB: sinkSide, cutEdges: crossing, counts: counts)
            var result = MaximumFlowResult(edgeFlows: flows.values, residualCapacities: residuals.values, cut: cut)
            // Share the two buffers used by the solve. Terminals supplied only
            // by the caller do not belong to the graph's vertex listing.
            result.inputOrder = (vertices.prefix(listedVertexCount), originals)
            return result
        }
    }

    /// A backward arc undoes flow on one occurrence. Observers and results use
    /// the total for its descriptor. Only floating-point totals need extra precision.
    @usableFromInline
    struct FlowAssignments<Edge: Hashable, Flow: AdditiveArithmetic & Comparable> {
        @usableFromInline let floating: Bool
        @usableFromInline var direct: [Edge: Flow] = [:]
        @usableFromInline var totals: [Edge: CompensatedSum<Flow>] = [:]

        @inlinable
        init(floating: Bool, capacity: Int) {
            self.floating = floating
            if floating {
                totals.reserveCapacity(capacity)
            } else {
                direct.reserveCapacity(capacity)
            }
        }

        @inlinable
        mutating func initialize(_ edge: Edge) {
            if floating {
                totals[edge] = .init()
            } else {
                direct[edge] = .zero
            }
        }

        @inlinable
        mutating func record(_ amount: Flow, forward: Bool, on edge: Edge) -> Flow {
            // Use one lookup so a cancelling hash cannot trigger a second one.
            func add(to total: inout CompensatedSum<Flow>) -> Flow {
                total += forward ? amount : .zero - amount
                return total.rounded()
            }
            func update(_ total: inout Flow) -> Flow {
                if forward {
                    total += amount
                } else {
                    total -= amount
                }
                return total
            }
            return floating ? add(to: &totals[edge, default: .init()]) : update(&direct[edge, default: .zero])
        }

        @inlinable var values: [Edge: Flow] {
            floating ? totals.mapValues { $0.rounded() } : direct
        }
    }
#endif
