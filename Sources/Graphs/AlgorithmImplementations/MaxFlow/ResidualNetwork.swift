#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Each original edge owns two consecutive arcs. The backward capacity is
    /// exactly its current flow, even when the graph has parallel or opposite edges.
    @usableFromInline
    struct ResidualNetwork<Vertex: Hashable, Edge: Hashable, Flow: AdditiveArithmetic & Comparable> {
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline let vertices: [Vertex]
        @usableFromInline let listedVertexCount: Int
        @usableFromInline let source: Int
        @usableFromInline let sink: Int
        @usableFromInline let outgoing: [[Int]]
        @usableFromInline let destination: [Int]
        @usableFromInline let originals: [Edge]
        @usableFromInline var capacity: [Flow]

        @inlinable
        init<G: VertexListGraph & IncidenceGraph & EdgeListGraph>(
            graph: G,
            source: Vertex,
            sink: Vertex,
            capacityCost: CostDefinition<G, Flow>
        ) where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            let cancellation = GraphCancellation(G.self)
            self.cancellation = cancellation
            var vertices = cancellation.collected(graph.vertices())
            let listedCount = vertices.count
            var indices: [Vertex: Int]
            if cancellation.enabled {
                // Growing the dictionary can rehash a whole prefix after one key cancels.
                // Reserve room for the listing and up to two unlisted terminals.
                indices = Dictionary(minimumCapacity: listedCount + 2)
                for (index, vertex) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { break }
                    indices[vertex] = index
                }
            } else {
                indices = VertexOrdering(orderedVertices: vertices).vertexPositions
            }

            // Include isolated terminals supplied by the caller without adding them to the listing.
            func position(of terminal: Vertex) -> Int? {
                guard !cancellation.hasRunOut else { return nil }
                if let index = indices[terminal] { return index }
                guard !cancellation.hasRunOut else { return nil }
                let index = vertices.count
                indices[terminal] = index
                vertices.append(terminal)
                return index
            }
            guard let start = position(of: source), let end = position(of: sink), !cancellation.hasRunOut else {
                // Keep both terminals addressable without any further hashing or comparisons.
                self.vertices = [source, sink]
                listedVertexCount = 0
                self.source = 0
                self.sink = 1
                outgoing = [[], []]
                destination = []
                originals = []
                capacity = []
                return
            }
            self.vertices = vertices
            listedVertexCount = listedCount
            self.source = start
            self.sink = end
            var outgoing = Array(repeating: [Int](), count: vertices.count)
            var destination: [Int] = []
            var originals: [Edge] = []
            var capacity: [Flow] = []
            // Enumerate edges once. Some stores scan their full edge list for each incidence query.
            var edges = cancellation.hasRunOut ? nil : graph.edges().makeIterator()
            while !cancellation.hasRunOut, let edge = edges?.next() {
                guard !cancellation.hasRunOut else { break }
                guard let start = graph.source(of: edge), !cancellation.hasRunOut, let from = indices[start],
                    !cancellation.hasRunOut, let end = graph.destination(of: edge), !cancellation.hasRunOut, let to = indices[end]
                else { continue }
                guard !cancellation.hasRunOut else { break }
                let forward = capacity.count
                outgoing[from].append(forward)
                outgoing[to].append(forward + 1)
                destination.append(to)
                destination.append(from)
                originals.append(edge)
                capacity.append(capacityCost.costToExplore(edge, graph))
                capacity.append(.zero)
            }
            self.outgoing = outgoing
            self.destination = destination
            self.originals = originals
            self.capacity = capacity
        }

        @inlinable
        mutating func push(_ amount: Flow, through arc: Int) {
            capacity[arc] -= amount
            capacity[arc ^ 1] += amount
        }

        /// Follows parent arcs from the sink and returns the path in augmentation order.
        @inlinable
        func augmentingPath(parents: [Int]) -> (arcs: [Int], bottleneck: Flow)? {
            guard !cancellation.hasRunOut, parents[sink] >= 0 else { return nil }
            var arcs: [Int] = []
            var bottleneck = capacity[parents[sink]]
            var vertex = sink
            while vertex != source {
                guard !cancellation.hasRunOut else { return nil }
                let arc = parents[vertex]
                arcs.append(arc)
                bottleneck = min(bottleneck, capacity[arc])
                vertex = destination[arc ^ 1]
            }
            arcs.reverse()
            return (arcs, bottleneck)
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

        /// A backward arc undoes flow on one occurrence. Observers see the
        /// total for its descriptor, just like the result and caller-owned map.
        @inlinable
        static func record(_ amount: Flow, forward: Bool, in total: inout Flow) -> Flow {
            if forward {
                total += amount
            } else {
                total -= amount
            }
            return total
        }

        /// Each frame remembers the next arc to try when a descendant reaches a dead end.
        @usableFromInline
        func depthFirstParents(discovered: (Edge, Flow, Vertex, Int) -> Void) -> [Int] {
            var parent = Array(repeating: -1, count: vertices.count)
            parent[source] = -2
            var stack = [(vertex: source, next: 0)]
            while let frame = stack.last, frame.vertex != sink, !cancellation.hasRunOut {
                let arcs = outgoing[frame.vertex]
                guard frame.next < arcs.count else {
                    stack.removeLast()
                    continue
                }
                stack[stack.count - 1].next += 1
                let arc = arcs[frame.next]
                let next = destination[arc]
                guard capacity[arc] > .zero, parent[next] == -1 else { continue }
                parent[next] = arc
                discovered(originals[arc / 2], capacity[arc], vertices[next], stack.count)
                stack.append((next, 0))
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
                for arc in outgoing[vertex] {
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
            for (source, row) in outgoing.enumerated() {
                guard !cancellation.hasRunOut else { return false }
                for arc in row {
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
            var observed: [Edge: Flow] = [:]
            // Keep each interruptible update from rehashing earlier descriptors.
            if aggregate && cancellation.enabled { observed.reserveCapacity(originals.count) }
            var total = Flow.zero
            while !cancellation.hasRunOut {
                searchStarted()
                guard !cancellation.hasRunOut else { break }
                let parent = depthFirst ? depthFirstParents(discovered: discovered) : breadthFirstParents(discovered: discovered)
                guard let path = augmentingPath(parents: parent) else { return total }
                pathFound?(path.arcs.map { originals[$0 / 2] }, path.bottleneck)
                augment(path.arcs, by: path.bottleneck) { edge, flow, forward in
                    guard let updated else { return }
                    let value = aggregate ? Self.record(path.bottleneck, forward: forward, in: &observed[edge, default: .zero]) : flow
                    guard !cancellation.hasRunOut else { return }
                    updated(edge, value)
                }
                total += path.bottleneck
            }
            return total
        }

        @inlinable
        func writeFlows(total: Flow, to flows: inout some MutablePropertyMap<Edge, Flow>) -> Flow {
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
        func result(total: Flow) -> MaxFlowResult<Vertex, Edge, Flow> {
            // The cancellation scope discards this result. Avoid finishing the cut and flow maps.
            func interrupted() -> MaxFlowResult<Vertex, Edge, Flow> {
                .init(flowValue: .zero, edgeFlows: [:], residualCapacities: [:], minCutEdges: [], sourceSideVertices: [], sinkSideVertices: [])
            }
            guard !cancellation.hasRunOut else { return interrupted() }
            var reachable = Array(repeating: false, count: vertices.count)
            var queue = [source]
            var head = 0
            reachable[source] = true
            while head < queue.count {
                for arc in outgoing[queue[head]] {
                    guard !cancellation.hasRunOut else { return interrupted() }
                    guard capacity[arc] > .zero else { continue }
                    let next = destination[arc]
                    if !reachable[next] {
                        reachable[next] = true
                        queue.append(next)
                    }
                }
                head += 1
            }
            var flows = [Edge: Flow](minimumCapacity: originals.count)
            var residuals = [Edge: Flow](minimumCapacity: originals.count)
            var crossing: [Edge] = []
            for (index, edge) in originals.enumerated() {
                guard !cancellation.hasRunOut else { return interrupted() }
                let forward = 2 * index
                flows[edge, default: .zero] += capacity[forward + 1]
                guard !cancellation.hasRunOut else { return interrupted() }
                residuals[edge, default: .zero] += capacity[forward]
                if reachable[destination[forward + 1]] && !reachable[destination[forward]] { crossing.append(edge) }
            }
            // The input sequence may be exhausted. Only listed vertices belong on the sink side.
            var sourceSide = Set<Vertex>(minimumCapacity: queue.count)
            var sinkSide = Set<Vertex>(minimumCapacity: max(0, listedVertexCount - queue.count))
            for (index, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return interrupted() }
                if reachable[index] {
                    sourceSide.insert(vertex)
                } else if index < listedVertexCount {
                    sinkSide.insert(vertex)
                }
            }
            guard !cancellation.hasRunOut else { return interrupted() }
            return .init(
                flowValue: total,
                edgeFlows: flows,
                residualCapacities: residuals,
                minCutEdges: crossing,
                sourceSideVertices: sourceSide,
                sinkSideVertices: sinkSide
            )
        }
    }
#endif
