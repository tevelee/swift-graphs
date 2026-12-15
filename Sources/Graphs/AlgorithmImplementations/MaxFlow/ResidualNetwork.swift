#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Each original edge owns two consecutive arcs. The backward capacity is
    /// exactly its current flow, even when the graph has parallel or opposite edges.
    @usableFromInline
    struct ResidualNetwork<Vertex: Hashable, Edge: Hashable, Flow: AdditiveArithmetic & Comparable> {
        @usableFromInline let vertices: [Vertex]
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
            var vertices = Array(graph.vertices())
            var indices = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
            // Keep isolated terminals addressable even when supplied by a caller.
            for terminal in [source, sink] where indices[terminal] == nil {
                indices[terminal] = vertices.count
                vertices.append(terminal)
            }
            self.vertices = vertices
            self.source = indices[source]!
            self.sink = indices[sink]!
            var outgoing = Array(repeating: [Int](), count: vertices.count)
            var destination: [Int] = []
            var originals: [Edge] = []
            var capacity: [Flow] = []
            // Enumerate edges once. Some stores scan their full edge list for each incidence query.
            for edge in graph.edges() {
                guard let start = graph.source(of: edge), let from = indices[start],
                    let end = graph.destination(of: edge), let to = indices[end]
                else { continue }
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
            guard parents[sink] >= 0 else { return nil }
            var arcs: [Int] = []
            var bottleneck = capacity[parents[sink]]
            var vertex = sink
            while vertex != source {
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
                push(amount, through: arc)
                updated(originals[arc / 2], capacity[arc | 1], arc.isMultiple(of: 2))
            }
        }

        /// Each frame remembers the next arc to try when a descendant reaches a dead end.
        @usableFromInline
        func depthFirstParents(discovered: (Edge, Flow, Vertex, Int) -> Void) -> [Int] {
            var parent = Array(repeating: -1, count: vertices.count)
            parent[source] = -2
            var stack = [(vertex: source, next: 0)]
            while let frame = stack.last, frame.vertex != sink {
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
            while head < queue.count {
                let vertex = queue[head]
                if vertex == sink { break }
                for arc in outgoing[vertex] where capacity[arc] > .zero {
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

        /// Shares augmentation, observation and residual updates across both path searches.
        @inlinable
        mutating func maximumFlow(
            depthFirst: Bool = false,
            while shouldContinue: () -> Bool,
            searchStarted: () -> Void,
            discovered: (Edge, Flow, Vertex, Int) -> Void,
            pathFound: (([Edge], Flow) -> Void)?,
            updated: (Edge, Flow) -> Void
        ) -> Flow {
            var total = Flow.zero
            while shouldContinue() {
                searchStarted()
                let parent = depthFirst ? depthFirstParents(discovered: discovered) : breadthFirstParents(discovered: discovered)
                guard let path = augmentingPath(parents: parent) else { return total }
                pathFound?(path.arcs.map { originals[$0 / 2] }, path.bottleneck)
                augment(path.arcs, by: path.bottleneck) { edge, flow, _ in updated(edge, flow) }
                total += path.bottleneck
            }
            return total
        }

        @inlinable
        func writeFlows(to flows: inout some MutablePropertyMap<Edge, Flow>) {
            // The caller can supply a prepopulated map or a nonzero default.
            for edge in originals { flows[edge] = .zero }
            for (index, edge) in originals.enumerated() {
                flows[edge] += capacity[2 * index + 1]
            }
        }

        @inlinable
        func result<G: VertexListGraph>(in graph: G, total: Flow) -> MaxFlowResult<Vertex, Edge, Flow>
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            var reachable = Array(repeating: false, count: vertices.count)
            var queue = [source]
            var head = 0
            reachable[source] = true
            while head < queue.count {
                for arc in outgoing[queue[head]] where capacity[arc] > .zero {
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
                let forward = 2 * index
                flows[edge, default: .zero] += capacity[forward + 1]
                residuals[edge, default: .zero] += capacity[forward]
                if reachable[destination[forward + 1]] && !reachable[destination[forward]] { crossing.append(edge) }
            }
            let sourceSide = Set(queue.map { vertices[$0] })
            return .init(
                flowValue: total,
                edgeFlows: flows,
                residualCapacities: residuals,
                minCutEdges: crossing,
                sourceSideVertices: sourceSide,
                sinkSideVertices: Set(graph.vertices()).subtracting(sourceSide)
            )
        }
    }
#endif
