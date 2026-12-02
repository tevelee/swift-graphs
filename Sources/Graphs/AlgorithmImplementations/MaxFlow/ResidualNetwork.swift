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

        /// Breadth-first augmenting paths for the two path-at-a-time algorithms.
        @inlinable
        mutating func maximumFlow(
            searchStarted: () -> Void,
            discovered: (Edge, Flow, Vertex, Int) -> Void,
            pathFound: (([Edge], Flow) -> Void)?,
            updated: (Edge, Flow) -> Void
        ) -> Flow {
            var total = Flow.zero
            while true {
                searchStarted()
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
                guard parent[sink] >= 0 else { return total }
                var amount = capacity[parent[sink]]
                var path: [Int] = []
                var vertex = sink
                while vertex != source {
                    let arc = parent[vertex]
                    path.append(arc)
                    amount = min(amount, capacity[arc])
                    vertex = destination[arc ^ 1]
                }
                pathFound?(path.reversed().map { originals[$0 / 2] }, amount)
                for arc in path.reversed() {
                    push(amount, through: arc)
                    updated(originals[arc / 2], capacity[arc | 1])
                }
                total += amount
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
                flows[edge] = capacity[forward + 1]
                residuals[edge] = capacity[forward]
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
