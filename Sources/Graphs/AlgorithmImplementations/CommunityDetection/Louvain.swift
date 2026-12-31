#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension Louvain {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Louvain community detection advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A phase started.
            case phaseStarted(Int)
            /// A vertex moved to another community. When a whole community joins another, each of its vertices moves.
            case vertexMoved(vertex: Vertex, community: Int)
            /// Modularity improved to the supplied value.
            case modularityImproved(Double)
            /// An iteration completed with the supplied modularity.
            case iterationCompleted(phase: Int, modularity: Double)
        }

        /// Typed selectors for Louvain events.
        public enum EventCases {
            /// Selects phase starts.
            public static var phaseStarted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .phaseStarted(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects vertex moves.
            public static var vertexMoved: AlgorithmEventCase<Event, (vertex: Vertex, community: Int)> {
                .init {
                    guard case .vertexMoved(let vertex, let community) = $0 else { return nil }
                    return (vertex, community)
                }
            }

            /// Selects modularity improvements.
            public static var modularityImproved: AlgorithmEventCase<Event, Double> {
                .init {
                    guard case .modularityImproved(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects completed iterations.
            public static var iterationCompleted: AlgorithmEventCase<Event, (phase: Int, modularity: Double)> {
                .init {
                    guard case .iterationCompleted(let phase, let modularity) = $0 else { return nil }
                    return (phase, modularity)
                }
            }
        }
    }

    extension Louvain.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    /// Finds the vertices that would stay where they are if ``Louvain`` scored them again.
    ///
    /// A vertex gets the same scores until a community that it touches gains or loses a vertex.
    @usableFromInline
    struct LouvainSettledVertices {
        @usableFromInline var changes = 0
        /// The number of changes up to the last one of each community.
        @usableFromInline var changed: [Int]
        /// The number of changes before each vertex was last scored.
        @usableFromInline var scored: [Int]

        @usableFromInline
        init(count: Int) {
            changed = Array(repeating: 0, count: count)
            scored = Array(repeating: -1, count: count)
        }

        @usableFromInline
        func contains(_ vertex: Int, links: ArraySlice<(vertex: Int, strength: Double)>, membership: [Int]) -> Bool {
            let scored = scored[vertex]
            guard changed[membership[vertex]] <= scored else { return false }
            return links.allSatisfy { changed[membership[$0.vertex]] <= scored }
        }

        @usableFromInline
        mutating func recordChange(of first: Int, and second: Int) {
            changes += 1
            changed[first] = changes
            changed[second] = changes
        }

        @usableFromInline
        mutating func recordScore(of vertex: Int, isRepeatable: Bool) {
            scored[vertex] = isRepeatable ? changes : -1
        }
    }

    /// One run of ``Louvain`` over a graph.
    @usableFromInline
    struct LouvainCommunityDetectionRun<Graph: IncidenceGraph & VertexListGraph>
    where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = Louvain<Graph>.Vertex
        @usableFromInline typealias Edge = Louvain<Graph>.Edge
        @usableFromInline typealias Event = Louvain<Graph>.Event

        /// The graph to detect communities in.
        @usableFromInline
        let graph: Graph

        /// Resolution parameter (default: 1.0).
        @usableFromInline
        let resolution: Double
        @usableFromInline typealias Ordering = (Graph, [Vertex]) -> (visits: [Vertex], rows: OrderingRows<Graph>?)
        @usableFromInline var order: Ordering?
        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Creates a new Louvain community detection algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to detect communities in
        ///   - resolution: Resolution parameter for modularity optimization
        @inlinable
        init(on graph: Graph, resolution: Double = 1.0) {
            self.graph = graph
            self.resolution = resolution
        }

        /// Detects communities using the Louvain method.
        ///
        /// - Parameter observation: An optional algorithm observation.
        /// - Returns: The community detection result. Each distinct vertex belongs to one community. Vertices
        ///   and communities follow first encounter order in the graph.
        @inlinable
        func communities(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CommunityDetectionResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            let index = graph.vertexIndex()
            let vertices = index.descriptors.elements
            let visits: [Int]
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            let prepared = order?(graph, vertices)
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            if let order = prepared?.visits {
                let indices = order.compactMap { index[$0] }
                visits = indices.count == vertices.count && Set(indices).count == vertices.count ? indices : Array(vertices.indices)
            } else {
                visits = Array(vertices.indices)
            }
            var outgoing: [(vertex: Int, strength: Double)] = []
            var starts = [0]
            starts.reserveCapacity(vertices.count + 1)
            var largest = 0.0
            func collect<Rows: IncidenceGraph<Vertex, Edge>>(_ rows: Rows) {
                for vertex in vertices {
                    guard !cancellation.hasRunOut else { return }
                    rows.forEachDestination(from: vertex, cancellation: cancellation) { edge, end in
                        guard let w = index[end] else { return }
                        let value = strength?.strength(of: edge, in: graph) ?? 1
                        guard value > 0 else { return }
                        largest = max(largest, value)
                        outgoing.append((w, value))
                    }
                    starts.append(outgoing.count)
                }
            }
            if let rows = prepared?.rows { collect(rows) } else { collect(graph) }

            guard !cancellation.hasRunOut else { return .init(communities: []) }

            // A power of two preserves ties. Leave 64 bits of exponent range
            // for weak links to add up before dividing by the total. Even with
            // Int.max links the scaled total stays below 2¹²⁸, so its square fits.
            let scale = largest < 1 ? largest.binade : max(1, largest.binade / 0x1p64)
            var outStrength = Array(repeating: 0.0, count: vertices.count)
            var inStrength = outStrength
            for v in vertices.indices {
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                for i in starts[v] ..< starts[v + 1] {
                    let (w, raw) = outgoing[i]
                    let value = raw / scale
                    outgoing[i].strength = value
                    outStrength[v] += value
                    inStrength[w] += value
                }
            }
            guard
                let level = Level(
                    visits: visits,
                    names: Array(vertices.indices),
                    outgoing: outgoing,
                    starts: starts,
                    outStrength: outStrength,
                    inStrength: inStrength,
                    cancellation: cancellation
                )
            else { return .init(communities: []) }
            return optimize(vertices: vertices, initial: level, observation: observation)
        }

        // FastTwoSum takes the larger magnitude first.
        @usableFromInline
        static func sumError(_ a: Double, _ b: Double, sum: Double) -> Double {
            abs(a) >= abs(b) ? (a - sum) + b : (b - sum) + a
        }

        // Keep the low bits lost to rounding the products and their sum. Scaling
        // protects the inputs, but equal insertion scores can still differ by an ulp.
        @usableFromInline
        static func weightedScore(
            links: Double,
            total: Double,
            outgoing: Double,
            incoming: Double,
            outVolume: Double,
            inVolume: Double,
            resolution: Double
        ) -> Double {
            let first = outgoing * inVolume
            let second = incoming * outVolume
            let expected = first + second
            let additionError = sumError(first, second, sum: expected)
            let productError = (-first).addingProduct(outgoing, inVolume) + (-second).addingProduct(incoming, outVolume)
            let observed = links * total
            let difference = observed.addingProduct(-resolution, expected)
            let observedError = (-observed).addingProduct(links, total)
            return (difference + observedError).addingProduct(-resolution, additionError + productError)
        }

        /// Links and strengths between units that move as a whole. A unit is a single vertex at first, and
        /// later a community that the previous level found.
        @usableFromInline
        struct Level {
            @usableFromInline let visits: [Int]
            /// The community in which each unit starts, as events number it.
            @usableFromInline let names: [Int]
            @usableFromInline let outStrength: [Double]
            @usableFromInline let inStrength: [Double]
            @usableFromInline let links: [(vertex: Int, strength: Double)]
            @usableFromInline let rows: [(start: Int, incoming: Int, end: Int)]

            @usableFromInline
            init?(
                visits: [Int],
                names: [Int],
                outgoing: [(vertex: Int, strength: Double)],
                starts: [Int],
                outStrength: [Double],
                inStrength: [Double],
                cancellation: GraphCancellation
            ) {
                self.visits = visits
                self.names = names
                self.outStrength = outStrength
                self.inStrength = inStrength
                var inDegree = Array(repeating: 0, count: names.count)
                for edge in outgoing {
                    guard !cancellation.hasRunOut else { return nil }
                    inDegree[edge.vertex] += 1
                }
                // Local moves follow links in both directions, so keep them next to each other.
                var links: [(vertex: Int, strength: Double)] = Array(repeating: (0, 0), count: 2 * outgoing.count)
                var rows: [(start: Int, incoming: Int, end: Int)] = []
                rows.reserveCapacity(names.count)
                for v in names.indices {
                    let start = rows.last?.end ?? 0
                    let incoming = start + starts[v + 1] - starts[v]
                    rows.append((start, incoming, incoming + inDegree[v]))
                }
                var next = rows.map(\.incoming)
                for v in names.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    for (offset, i) in (starts[v] ..< starts[v + 1]).enumerated() {
                        let (w, value) = outgoing[i]
                        links[rows[v].start + offset] = (w, value)
                        links[next[w]] = (v, value)
                        next[w] += 1
                    }
                }
                self.links = links
                self.rows = rows
            }

            @usableFromInline
            func outgoingEdges(of v: Int) -> ArraySlice<(vertex: Int, strength: Double)> {
                links[rows[v].start ..< rows[v].incoming]
            }
        }

        /// Turns each community into one unit, and gives the unit that each community becomes.
        ///
        /// Returns nil when no units came together, or when no links are left between the new ones.
        @usableFromInline
        static func merge(_ level: Level, membership: [Int], cancellation: GraphCancellation) -> (level: Level, units: [Int])? {
            var units = Array(repeating: -1, count: membership.count)
            for community in membership { units[community] = 0 }
            // Keep the communities in order, because the lower number wins a tie.
            var names: [Int] = []
            for community in units.indices where units[community] == 0 {
                units[community] = names.count
                names.append(level.names[community])
            }
            guard names.count < membership.count else { return nil }

            var visits: [Int] = []
            var visited = Array(repeating: false, count: names.count)
            var members = Array(repeating: [Int](), count: names.count)
            for v in level.visits {
                let unit = units[membership[v]]
                members[unit].append(v)
                guard !visited[unit] else { continue }
                visited[unit] = true
                visits.append(unit)
            }

            var outgoing: [(vertex: Int, strength: Double)] = []
            var starts = [0]
            var outStrength = Array(repeating: 0.0, count: names.count)
            var inStrength = outStrength
            var links = [Double?](repeating: nil, count: names.count)
            var ends: [Int] = []
            var isLinked = false
            for unit in names.indices {
                guard !cancellation.hasRunOut else { return nil }
                for v in members[unit] {
                    outStrength[unit] += level.outStrength[v]
                    inStrength[unit] += level.inStrength[v]
                    for (w, value) in level.outgoingEdges(of: v) {
                        let end = units[membership[w]]
                        if links[end] == nil { ends.append(end) }
                        links[end] = (links[end] ?? 0) + value
                    }
                }
                for end in ends {
                    guard let value = links[end] else { continue }
                    links[end] = nil
                    if end != unit { isLinked = true }
                    outgoing.append((end, value))
                }
                starts.append(outgoing.count)
                ends.removeAll(keepingCapacity: true)
            }
            guard isLinked,
                let merged = Level(
                    visits: visits,
                    names: names,
                    outgoing: outgoing,
                    starts: starts,
                    outStrength: outStrength,
                    inStrength: inStrength,
                    cancellation: cancellation
                )
            else { return nil }
            return (merged, units)
        }

        // All graph and strength reads are complete. Poll cancellation during the
        // buffered passes as well, including between events on the last iteration.
        @inlinable
        func optimize(
            vertices: [Vertex],
            initial: Level,
            observation: AlgorithmObservation<Event>?
        ) -> CommunityDetectionResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            var level = initial
            var progress = Progress(total: initial.outStrength.reduce(0, +))
            // The unit that holds each vertex, and the vertices of each unit for reporting its moves.
            var units = level.names
            var members = observation == nil ? [] : level.names.map { [$0] }

            while true {
                let membership = settle(level, progress: &progress, cancellation: cancellation, observation: observation) { unit, community in
                    for vertex in members[unit] {
                        guard !cancellation.hasRunOut else { return }
                        observation?.receive(.vertexMoved(vertex: vertices[vertex], community: community))
                    }
                }
                guard let membership else { return .init(communities: []) }

                // No single unit can improve the score any more. Two whole communities still might.
                let merged = Self.merge(level, membership: membership, cancellation: cancellation)
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                let next = merged?.units ?? Array(membership.indices)
                for v in units.indices { units[v] = next[membership[units[v]]] }
                guard let merged else { break }
                level = merged.level
                guard observation != nil else { continue }
                members = Array(repeating: [], count: level.names.count)
                for (v, unit) in units.enumerated() { members[unit].append(v) }
            }

            return CommunityDetectionResult(vertices: vertices, membership: units, modularity: progress.modularity, cancellation: cancellation)
        }

        /// What carries over from one level to the next.
        @usableFromInline
        struct Progress {
            @usableFromInline let total: Double
            @usableFromInline var phase = 0
            @usableFromInline var modularity = 0.0

            @inlinable
            init(total: Double) { self.total = total }
        }

        /// Moves single units until no move helps, and gives the community of each unit.
        ///
        /// Returns nil if the task was cancelled.
        @inlinable
        func settle(
            _ level: Level,
            progress: inout Progress,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?,
            reportMove: (_ unit: Int, _ community: Int) -> Void
        ) -> [Int]? {
            let m = progress.total
            // A weak link can pay a substantial penalty even when multiplying
            // its two strengths would underflow. Move a power of two from the
            // resolution to one factor. The largest volume product is m².
            let scale: Double
            if strength != nil, resolution >= 2, m > 0 {
                scale = min(resolution.binade, Double.greatestFiniteMagnitude.binade / 2 / (m * m).binade)
            } else {
                scale = 1
            }
            let remainingResolution = resolution / scale
            var membership = Array(level.names.indices)
            var outVolume = level.outStrength
            var inVolume = level.inStrength
            var settled = LouvainSettledVertices(count: membership.count)
            // A community has the position of the unit that starts it. Reset only the
            // slots used by this unit, including links that scaled down to zero.
            var links = [Double?](repeating: nil, count: membership.count)
            var candidates: [Int] = []
            var improved: Bool

            repeat {
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.phaseStarted(progress.phase))
                improved = false
                for v in level.visits {
                    guard !cancellation.hasRunOut else { return nil }
                    let home = membership[v]
                    let bounds = level.rows[v]
                    let row = level.links[bounds.start ..< bounds.end]
                    if settled.contains(v, links: row, membership: membership) { continue }
                    let outDegree = level.outStrength[v]
                    let inDegree = level.inStrength[v]
                    // Self-loops are internal both before and after a move.
                    for (w, value) in row where w != v {
                        let community = membership[w]
                        if links[community] == nil { candidates.append(community) }
                        links[community] = (links[community] ?? 0) + value
                    }
                    let previousVolume = (outVolume[home], inVolume[home])
                    outVolume[home] -= outDegree
                    inVolume[home] -= inDegree

                    // The change in Q times m² is the difference of the two insertion scores.
                    func insertionScore(_ community: Int) -> Double {
                        let weight = links[community] ?? 0
                        if strength == nil {
                            return weight * m - resolution * (outDegree * inVolume[community] + inDegree * outVolume[community])
                        }
                        return Self.weightedScore(
                            links: weight,
                            total: m,
                            outgoing: outDegree * scale,
                            incoming: inDegree * scale,
                            outVolume: outVolume[community],
                            inVolume: inVolume[community],
                            resolution: remainingResolution
                        )
                    }
                    var best = home
                    var bestScore = insertionScore(home)
                    for candidate in candidates {
                        let score = insertionScore(candidate)
                        links[candidate] = nil
                        if score > bestScore || (score == bestScore && best != home && candidate < best) {
                            best = candidate
                            bestScore = score
                        }
                    }
                    candidates.removeAll(keepingCapacity: true)
                    let volume = (outVolume[best], inVolume[best])
                    outVolume[best] += outDegree
                    inVolume[best] += inDegree
                    if best != home || previousVolume != (outVolume[home], inVolume[home]) { settled.recordChange(of: home, and: best) }
                    // Rounding can leave a different volume when the vertex is taken out again.
                    settled.recordScore(of: v, isRepeatable: (outVolume[best] - outDegree, inVolume[best] - inDegree) == volume)
                    if best != home {
                        guard !cancellation.hasRunOut else { return nil }
                        membership[v] = best
                        improved = true
                        if observation != nil { reportMove(v, level.names[best]) }
                    }
                }

                let previous = progress.modularity
                let volumes = (outgoing: outVolume, incoming: inVolume)
                guard let score = modularity(level, membership: membership, volumes: volumes, total: m, scale: scale, cancellation: cancellation)
                else { return nil }
                progress.modularity = score
                // Tiny weighted gains can disappear on rounding. Stop if a full pass stalls.
                if strength != nil && progress.phase > 0 && score <= previous { improved = false }
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.iterationCompleted(phase: progress.phase, modularity: score))
                guard !cancellation.hasRunOut else { return nil }
                if improved { observation?.receive(.modularityImproved(score)) }
                progress.phase += 1
            } while improved
            return cancellation.hasRunOut ? nil : membership
        }

        /// The modularity of a partition, or nil if the task was cancelled.
        @inlinable
        func modularity(
            _ level: Level,
            membership: [Int],
            volumes: (outgoing: [Double], incoming: [Double]),
            total: Double,
            scale: Double,
            cancellation: GraphCancellation
        ) -> Double? {
            guard total > 0 else { return 0 }
            let (outVolume, inVolume) = volumes
            var internalArcs = 0.0
            var expectedNumerator = 0.0
            var expectedError = 0.0
            for v in membership.indices {
                guard !cancellation.hasRunOut else { return nil }
                for (w, value) in level.outgoingEdges(of: v) where membership[w] == membership[v] { internalArcs += value }
                let outgoing = outVolume[v] * scale
                let product = outgoing * inVolume[v]
                let sum = expectedNumerator + product
                if strength != nil {
                    expectedError +=
                        (-product).addingProduct(outgoing, inVolume[v])
                        + Self.sumError(expectedNumerator, product, sum: sum)
                }
                expectedNumerator = sum
            }
            expectedNumerator += expectedError
            // Normalize large penalties first to avoid overflow. For small
            // products apply the remaining factor before dividing by m².
            let remaining = resolution / scale
            let square = total * total
            let fraction = expectedNumerator / square
            let penalty = fraction < Double.leastNormalMagnitude ? remaining * expectedNumerator / square : remaining * fraction
            return internalArcs / total - penalty
        }
    }
#endif
