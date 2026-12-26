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
        public enum Event {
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

    /// One run of ``Louvain`` over a graph.
    @usableFromInline
    struct LouvainCommunityDetectionRun<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>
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
        /// - Returns: The community detection result. Each community lists its vertices in the graph's vertex
        ///   order, and communities are listed by their first vertex.
        @inlinable
        func communities(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CommunityDetectionResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            let vertices = Array(graph.vertices())
            let index = VertexOrdering(orderedVertices: vertices).vertexPositions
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
            var outgoing = Array(repeating: [(Int, Double)](), count: vertices.count)
            var incoming = outgoing
            var largest = 0.0
            func collect<Rows: IncidenceGraph<Vertex, Edge>>(_ rows: Rows) {
                for (v, vertex) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { return }
                    rows.forEachDestination(from: vertex, cancellation: cancellation) { edge, end in
                        guard let w = index[end] else { return }
                        let value = strength?.strength(of: edge, in: graph) ?? 1
                        guard value > 0 else { return }
                        largest = max(largest, value)
                        outgoing[v].append((w, value))
                    }
                }
            }
            if let rows = prepared?.rows { collect(rows) } else { collect(graph) }

            guard !cancellation.hasRunOut else { return .init(communities: []) }

            // Dividing by the largest weight can round equal link sums differently.
            // Its power of two keeps the largest strength below two without rounding
            // representable binary ratios. Empty and all-zero inputs have no rows to scale.
            let scale = largest.binade
            var outStrength = Array(repeating: 0.0, count: vertices.count)
            var inStrength = outStrength
            for v in vertices.indices {
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                for i in outgoing[v].indices {
                    let (w, raw) = outgoing[v][i]
                    let value = raw / scale
                    outgoing[v][i].1 = value
                    incoming[w].append((v, value))
                    outStrength[v] += value
                    inStrength[w] += value
                }
            }
            return optimize(vertices: vertices, visits: visits, outgoing: (outgoing, outStrength), incoming: (incoming, inStrength), observation: observation)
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
            @usableFromInline var visits: [Int]
            @usableFromInline var outgoing: (rows: [[(Int, Double)]], strength: [Double])
            @usableFromInline var incoming: (rows: [[(Int, Double)]], strength: [Double])
            /// The community in which each unit starts, as events number it.
            @usableFromInline var names: [Int]

            @inlinable
            init(
                visits: [Int],
                outgoing: (rows: [[(Int, Double)]], strength: [Double]),
                incoming: (rows: [[(Int, Double)]], strength: [Double]),
                names: [Int]
            ) {
                self.visits = visits
                self.outgoing = outgoing
                self.incoming = incoming
                self.names = names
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

            var outgoing = (rows: Array(repeating: [(Int, Double)](), count: names.count), strength: Array(repeating: 0.0, count: names.count))
            var incoming = outgoing
            var links = [Double?](repeating: nil, count: names.count)
            var ends: [Int] = []
            var isLinked = false
            for unit in names.indices {
                guard !cancellation.hasRunOut else { return nil }
                for v in members[unit] {
                    outgoing.strength[unit] += level.outgoing.strength[v]
                    incoming.strength[unit] += level.incoming.strength[v]
                    for (w, value) in level.outgoing.rows[v] {
                        let end = units[membership[w]]
                        if links[end] == nil { ends.append(end) }
                        links[end] = (links[end] ?? 0) + value
                    }
                }
                for end in ends {
                    guard let value = links[end] else { continue }
                    links[end] = nil
                    if end != unit { isLinked = true }
                    outgoing.rows[unit].append((end, value))
                    incoming.rows[end].append((unit, value))
                }
                ends.removeAll(keepingCapacity: true)
            }
            guard isLinked else { return nil }
            return (Level(visits: visits, outgoing: outgoing, incoming: incoming, names: names), units)
        }

        // All graph and strength reads are complete. Poll cancellation during the
        // buffered passes as well, including between events on the last iteration.
        @inlinable
        func optimize(
            vertices: [Vertex],
            visits: [Int],
            outgoing: (rows: [[(Int, Double)]], strength: [Double]),
            incoming: (rows: [[(Int, Double)]], strength: [Double]),
            observation: AlgorithmObservation<Event>?
        ) -> CommunityDetectionResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            var level = Level(visits: visits, outgoing: outgoing, incoming: incoming, names: Array(vertices.indices))
            var progress = Progress(total: outgoing.strength.reduce(0, +))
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
            let (outgoing, incoming, m) = (level.outgoing, level.incoming, progress.total)
            var membership = Array(outgoing.strength.indices)
            var outVolume = outgoing.strength
            var inVolume = incoming.strength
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
                    let outDegree = outgoing.strength[v]
                    let inDegree = incoming.strength[v]
                    // Self-loops are internal both before and after a move.
                    func accumulate(_ row: [(Int, Double)]) {
                        for (w, value) in row where w != v {
                            let community = membership[w]
                            if links[community] == nil { candidates.append(community) }
                            links[community] = (links[community] ?? 0) + value
                        }
                    }
                    accumulate(outgoing.rows[v])
                    accumulate(incoming.rows[v])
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
                            outgoing: outDegree,
                            incoming: inDegree,
                            outVolume: outVolume[community],
                            inVolume: inVolume[community],
                            resolution: resolution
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
                    outVolume[best] += outDegree
                    inVolume[best] += inDegree
                    if best != home {
                        guard !cancellation.hasRunOut else { return nil }
                        membership[v] = best
                        improved = true
                        if observation != nil { reportMove(v, level.names[best]) }
                    }
                }

                let previous = progress.modularity
                let volumes = (outgoing: outVolume, incoming: inVolume)
                guard let score = modularity(level, membership: membership, volumes: volumes, total: m, cancellation: cancellation) else { return nil }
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
            cancellation: GraphCancellation
        ) -> Double? {
            guard total > 0 else { return 0 }
            let (outVolume, inVolume) = volumes
            var internalArcs = 0.0
            var expectedNumerator = 0.0
            var expectedError = 0.0
            for v in membership.indices {
                guard !cancellation.hasRunOut else { return nil }
                for (w, value) in level.outgoing.rows[v] where membership[w] == membership[v] { internalArcs += value }
                let product = outVolume[v] * inVolume[v]
                let sum = expectedNumerator + product
                if strength != nil {
                    expectedError +=
                        (-product).addingProduct(outVolume[v], inVolume[v])
                        + Self.sumError(expectedNumerator, product, sum: sum)
                }
                expectedNumerator = sum
            }
            expectedNumerator += expectedError
            // Normalize the expected fraction before scaling it by the resolution.
            return internalArcs / total - resolution * (expectedNumerator / (total * total))
        }
    }
#endif
