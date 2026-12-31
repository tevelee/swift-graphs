#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Stoer-Wagner algorithm for finding the global minimum cut of a weighted graph.
    ///
    /// The algorithm works by repeatedly performing a "minimum cut phase" using maximum adjacency ordering,
    /// then contracting the last two vertices. After V-1 phases, the lightest cut-of-the-phase is the global minimum cut.
    ///
    /// Each link between distinct vertices needs a nonnegative weight. A negative
    /// weight can make every phase miss the lightest cut, so the query returns
    /// `nil` before the first phase. Self-loops never cross a cut and are ignored.
    ///
    /// - Complexity: O(V · (V + E) · log V) on sparse graphs, including heap initialization and removal.
    ///   Dense graphs use a linear scan per selection and take O(V³).
    /// - Note: An edge joins its endpoints in both directions, so a directed graph and its `.undirected()` view get the same cut.
    ///   If a directed graph stores a connection as one edge each way, both of them count.
    public struct StoerWagner<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// Details about adding a vertex to a maximum-adjacency phase.
        public struct VertexAddition {
            /// The vertex added to the phase ordering.
            public let vertex: Vertex
            /// The vertex's accumulated adjacency weight when it was added, or the largest value of an integer type if it does not fit.
            public let weight: Weight

            /// Creates vertex-addition details.
            @inlinable
            init(vertex: Vertex, weight: Weight) {
                self.vertex = vertex
                self.weight = weight
            }
        }

        /// Details about a completed minimum-cut phase.
        public struct PhaseCompletion {
            /// The zero-based phase index.
            public let phase: Int
            /// The cut weight found in the phase, or the largest value of an integer type if it does not fit.
            public let cutWeight: Weight

            /// Creates phase-completion details.
            @inlinable
            init(phase: Int, cutWeight: Weight) {
                self.phase = phase
                self.cutWeight = cutWeight
            }
        }

        /// Details about contracting two vertices.
        public struct VertexMerge {
            /// The vertex retained after contraction.
            public let retained: Vertex
            /// The vertex removed by contraction.
            public let removed: Vertex

            /// Creates vertex-merge details.
            @inlinable
            init(retained: Vertex, removed: Vertex) {
                self.retained = retained
                self.removed = removed
            }
        }

        /// An event emitted synchronously while Stoer-Wagner advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A minimum-cut phase started.
            case phaseStarted(Int)
            /// A vertex was added to the phase ordering.
            case vertexAdded(VertexAddition)
            /// A minimum-cut phase completed.
            case phaseCompleted(PhaseCompletion)
            /// Two contracted vertices were merged.
            case verticesMerged(VertexMerge)
            /// The best known minimum cut improved.
            case minimumCutImproved(Weight)
        }

        /// Typed selectors for Stoer-Wagner events.
        public enum EventCases {
            /// Selects phase starts.
            public static var phaseStarted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .phaseStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects vertices added to the phase ordering.
            public static var vertexAdded: AlgorithmEventCase<Event, VertexAddition> {
                .init {
                    guard case .vertexAdded(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects completed phases.
            public static var phaseCompleted: AlgorithmEventCase<Event, PhaseCompletion> {
                .init {
                    guard case .phaseCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects contracted vertex merges.
            public static var verticesMerged: AlgorithmEventCase<Event, VertexMerge> {
                .init {
                    guard case .verticesMerged(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects improvements to the best known minimum cut.
            public static var minimumCutImproved: AlgorithmEventCase<Event, Weight> {
                .init {
                    guard case .minimumCutImproved(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The edge weight definition.
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a new Stoer-Wagner algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.edgeWeight = weight
        }

        @usableFromInline typealias Total = RelaxationDistance<Weight>

        /// Internal representation of the contracted graph for vertex merging without mutating the input.
        ///
        /// Super-vertices are positions in the vertex index, so no phase hashes a vertex.
        @usableFromInline
        struct ContractedGraph {
            @usableFromInline typealias Link = (neighbor: Int, weight: Total)

            /// The super-vertices still active in the contracted graph, in vertex-list order.
            @usableFromInline
            var activeVertices: [Int]
            /// Combined edge weights between super-vertices. A row holds each neighbor once.
            /// Heavy cuts that lose can weigh more than the weight type holds, so the sums need more room than the result.
            @usableFromInline
            var adjacency: [[Link]]
            /// Original vertices contained in each super-vertex.
            @usableFromInline
            var members: [[Int]]
            /// Where each neighbor sits in the row being edited, or -1. Every edit leaves it cleared.
            @usableFromInline
            var positions: [Int]

            /// Starts without edges, with one active position for each distinct vertex.
            @usableFromInline
            init(count: Int) {
                activeVertices = Array(0 ..< count)
                adjacency = Array(repeating: [], count: count)
                members = (0 ..< count).map { [$0] }
                positions = Array(repeating: -1, count: count)
            }

            /// Opens a row for constant-time lookups. Balance with ``endEditing(_:)``.
            @inlinable
            mutating func beginEditing(_ vertex: Int) {
                for (position, link) in adjacency[vertex].enumerated() { positions[link.neighbor] = position }
            }

            @inlinable
            mutating func endEditing(_ vertex: Int) {
                for link in adjacency[vertex] { positions[link.neighbor] = -1 }
            }

            /// The number of links in all rows.
            @inlinable
            var linkCount: Int { activeVertices.reduce(0) { $0 + adjacency[$1].count } }

            /// Adds weight to a link in the row opened with ``beginEditing(_:)``.
            @inlinable
            mutating func add(_ weight: Total, to neighbor: Int, from vertex: Int) {
                let position = positions[neighbor]
                if position == -1 {
                    positions[neighbor] = adjacency[vertex].count
                    adjacency[vertex].append((neighbor, .zero + weight))
                } else {
                    let current = adjacency[vertex][position].weight
                    adjacency[vertex][position].weight = current + weight
                }
            }
        }

        /// The super-vertices that a phase has not ordered yet. The one with the most weight comes first, and the earlier one on a tie.
        @usableFromInline
        struct Candidates {
            @usableFromInline typealias Candidate = (vertex: Int, weight: Total)

            @usableFromInline
            var candidates: [Candidate] = []
            /// Where each super-vertex sits in `candidates`, or -1.
            @usableFromInline
            var positions: [Int]
            /// Whether `candidates` is a binary heap. Scanning all of them is faster if most of their weights change every time.
            @usableFromInline
            let isHeap: Bool

            @inlinable
            init(_ vertices: [Int], except first: Int, count: Int, linkCount: Int) {
                positions = Array(repeating: -1, count: count)
                candidates.reserveCapacity(vertices.count)
                // Without weights, vertex-list order is a heap.
                for vertex in vertices where vertex != first {
                    positions[vertex] = candidates.count
                    candidates.append((vertex, .zero))
                }
                // A phase changes one weight per link. In a heap, that takes about as long as scanning 16 candidates.
                let count = UInt64(candidates.count)
                let square = count.multipliedReportingOverflow(by: count)
                isHeap = square.overflow || UInt64(linkCount) < square.partialValue / 32
            }

            @inlinable
            var isEmpty: Bool { candidates.isEmpty }

            @inlinable
            static func precedes(_ lhs: Candidate, _ rhs: Candidate) -> Bool {
                lhs.weight > rhs.weight || (lhs.weight == rhs.weight && lhs.vertex < rhs.vertex)
            }

            /// Adds the weights of the links from a super-vertex that the phase has just ordered.
            @inlinable
            @inline(__always)
            mutating func add(_ links: [ContractedGraph.Link]) {
                for (vertex, weight) in links {
                    let position = positions[vertex]
                    guard position != -1 else { continue }
                    candidates[position].weight += weight
                    guard isHeap else { continue }
                    moveUp(from: position)
                }
            }

            @inlinable
            @inline(__always)
            mutating func removeFirst() -> Candidate {
                let first = isHeap ? 0 : firstPosition()
                let candidate = candidates[first]
                positions[candidate.vertex] = -1
                let last = candidates.removeLast()
                if first < candidates.count {
                    candidates[first] = last
                    positions[last.vertex] = first
                    if isHeap { moveDown(from: first) }
                }
                return candidate
            }

            @inlinable
            @inline(__always)
            func firstPosition() -> Int {
                var first = 0
                var best = candidates[0]
                for position in 1 ..< candidates.count {
                    let candidate = candidates[position]
                    if Self.precedes(candidate, best) { (first, best) = (position, candidate) }
                }
                return first
            }

            @inlinable
            mutating func moveUp(from start: Int) {
                let candidate = candidates[start]
                var position = start
                while position > 0 {
                    let parent = (position - 1) / 2
                    guard Self.precedes(candidate, candidates[parent]) else { break }
                    candidates[position] = candidates[parent]
                    positions[candidates[position].vertex] = position
                    position = parent
                }
                candidates[position] = candidate
                positions[candidate.vertex] = position
            }

            @inlinable
            mutating func moveDown(from start: Int) {
                let candidate = candidates[start]
                var position = start
                while true {
                    var child = 2 * position + 1
                    guard child < candidates.count else { break }
                    if child + 1 < candidates.count, Self.precedes(candidates[child + 1], candidates[child]) { child += 1 }
                    guard Self.precedes(candidates[child], candidate) else { break }
                    candidates[position] = candidates[child]
                    positions[candidates[position].vertex] = position
                    position = child
                }
                candidates[position] = candidate
                positions[candidate.vertex] = position
            }
        }

        /// Computes the global minimum cut using the Stoer-Wagner algorithm.
        ///
        /// - Parameters:
        ///   - graph: The weighted graph
        ///   - observation: An optional observation to observe algorithm progress
        /// - Returns: The minimum cut, or `nil` if the graph has fewer than two
        ///   vertices, a link between distinct vertices has a negative weight,
        ///   or the computation is interrupted by task cancellation.
        ///   When using `withTaskCancellation`, the enclosing call throws
        ///   `CancellationError` on cancellation.
        @inlinable
        public func minimumCut(in graph: Graph, observation: AlgorithmObservation<Event>?) -> MinimumCutResult<Vertex, Edge, Weight>? {
            let cancellation = GraphCancellation(Graph.self)
            // A filtered view can retain a single-pass listing while checking symmetry.
            // Indexing first would leave that check with an empty graph.
            guard let undirected = cancellation.checkedRead(graph.isUndirected) else { return nil }
            let index = graph.vertexIndex()
            let allVertices = index.descriptors.elements
            guard allVertices.count >= 2, !cancellation.hasRunOut else { return nil }

            // Custom undirected graphs may supply single-pass rows and no way
            // to derive the opposite incidence from a stored edge descriptor.
            var incidences: [Edge]? = undirected && graph.needsReverseIncidenceScan ? [] : nil
            // Directed links need both endpoints in the contracted graph. Keep
            // the descriptors in input order for the final cut as well.
            var edges = undirected ? nil : directedEdges(in: graph, index: index)
            guard !cancellation.hasRunOut,
                var contracted = buildContractedGraph(from: graph, index: index, edges: &edges, incidences: &incidences)
            else { return nil }

            var bestCutWeight: Total?
            var bestPartition: [Int]?

            var phase = 0
            while contracted.activeVertices.count > 1 {
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.phaseStarted(phase))

                guard !cancellation.hasRunOut,
                    let (s, t, cutOfPhaseWeight) = minimumCutPhase(
                        vertices: allVertices,
                        contracted: contracted,
                        cancellation: cancellation,
                        observation: observation
                    )
                else { return nil }

                observation?.receive(.phaseCompleted(.init(phase: phase, cutWeight: cutOfPhaseWeight.clamped)))
                guard !cancellation.hasRunOut else { return nil }

                // Track the best (minimum) cut
                if bestCutWeight == nil || cutOfPhaseWeight < bestCutWeight! {
                    bestCutWeight = cutOfPhaseWeight
                    bestPartition = contracted.members[t]
                    observation?.receive(.minimumCutImproved(cutOfPhaseWeight.clamped))
                    guard !cancellation.hasRunOut else { return nil }
                }

                // Merge t into s
                mergeVertices(s: s, t: t, in: &contracted)
                observation?.receive(.verticesMerged(.init(retained: allVertices[s], removed: allVertices[t])))

                phase += 1
            }

            guard !cancellation.hasRunOut, let partition = bestPartition else { return nil }

            return makeCut(in: graph, partition: partition, index: index, edges: edges, incidences: incidences)
        }

        /// Preserve a listing even when a generic caller knows only about outgoing rows.
        @inlinable
        func listedEdges(in graph: Graph) -> [Edge]? {
            func collect<List: EdgeListGraph>(_ list: List) -> [Edge]? {
                GraphCancellation(Graph.self).collected(list.edges()) as? [Edge]
            }
            guard let list = graph as? any EdgeListGraph else { return nil }
            return collect(list)
        }

        @inlinable
        func directedEdges(in graph: Graph, index: DescriptorIndex<Vertex>) -> [Edge] {
            if let edges = listedEdges(in: graph) { return edges }
            let cancellation = GraphCancellation(Graph.self)
            var edges: [Edge] = []
            cancellation.forEach(index.descriptors) { vertex in
                cancellation.forEach(graph.outgoingEdges(of: vertex)) { edges.append($0) }
            }
            return edges
        }

        @usableFromInline
        func makeCut(
            in graph: Graph,
            partition: [Int],
            index: DescriptorIndex<Vertex>,
            edges: [Edge]?,
            incidences: [Edge]?
        ) -> MinimumCutResult<Vertex, Edge, Weight>? {
            let cancellation = GraphCancellation(Graph.self)
            let allVertices = index.descriptors.elements
            // Use the same positions as the contracted graph. Insert each descriptor
            // once and poll between hashes, including the last insertion.
            var inB = Array(repeating: false, count: allVertices.count)
            for position in partition {
                guard !cancellation.hasRunOut else { return nil }
                inB[position] = true
            }
            var partitionA = Set<Vertex>(minimumCapacity: allVertices.count - partition.count)
            var partitionB = Set<Vertex>(minimumCapacity: partition.count)
            for (position, vertex) in allVertices.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                if inB[position] { partitionB.insert(vertex) } else { partitionA.insert(vertex) }
            }
            guard !cancellation.hasRunOut else { return nil }

            func crossesCut(_ edge: Edge) -> Bool {
                guard let source = graph.source(of: edge), !cancellation.hasRunOut,
                    let destination = graph.destination(of: edge), !cancellation.hasRunOut,
                    let first = index[source], !cancellation.hasRunOut,
                    let second = index[destination], !cancellation.hasRunOut
                else { return false }
                return inB[first] != inB[second]
            }

            // Preserve edge-list order and count each stored link once. Membership
            // additionally recognizes the reverse orientation of every crossing link.
            var cutEdges: [Edge] = []
            var actualCutWeight = Weight.zero
            guard let edges = edges ?? listedEdges(in: graph) else { return nil }
            for edge in edges {
                guard !cancellation.hasRunOut else { return nil }
                guard crossesCut(edge) else { continue }
                cutEdges.append(edge)
                actualCutWeight += edgeWeight.costToExplore(edge, graph)
            }
            guard !cancellation.hasRunOut else { return nil }
            let members: [Edge]
            if let incidences {
                var crossing: [Edge] = []
                for edge in incidences {
                    guard !cancellation.hasRunOut else { return nil }
                    if crossesCut(edge) { crossing.append(edge) }
                }
                members = crossing
            } else {
                members = graph.membershipDescriptors(for: cutEdges)
            }
            guard !cancellation.hasRunOut else { return nil }
            let counts = cancellation.cutEdgeCounts(for: members)
            guard !cancellation.hasRunOut else { return nil }
            return MinimumCutResult(
                cutWeight: actualCutWeight,
                partitionA: partitionA,
                partitionB: partitionB,
                cutEdges: cutEdges,
                counts: counts
            )
        }

        /// Builds the initial contracted graph from directed links or symmetric incidence rows.
        @inlinable
        func buildContractedGraph(from graph: Graph, index: DescriptorIndex<Vertex>, edges: inout [Edge]?, incidences: inout [Edge]?) -> ContractedGraph? {
            let cancellation = GraphCancellation(Graph.self)
            let vertices = index.descriptors
            var contracted = ContractedGraph(count: vertices.count)

            func linkWeight(_ edge: Edge) -> Total? {
                let value = edgeWeight.costToExplore(edge, graph)
                guard !cancellation.hasRunOut, value >= .zero else { return nil }
                return Total(value)
            }

            if let edges {
                var rows: [[ContractedGraph.Link]] = Array(repeating: [], count: vertices.count)
                for edge in edges {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let source = graph.source(of: edge), !cancellation.hasRunOut,
                        let destination = graph.destination(of: edge), !cancellation.hasRunOut,
                        let first = index[source], !cancellation.hasRunOut,
                        let second = index[destination], !cancellation.hasRunOut, first != second
                    else { continue }
                    guard let weight = linkWeight(edge) else { return nil }
                    rows[first].append((second, weight))
                    rows[second].append((first, weight))
                }
                for vertex in vertices.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    contracted.beginEditing(vertex)
                    for (neighbor, weight) in rows[vertex] { contracted.add(weight, to: neighbor, from: vertex) }
                    contracted.endEditing(vertex)
                }
                return contracted
            }

            // Without a listing the earlier endpoint supplies one representative
            // per link. Keep repeated descriptors for parallel links and skip loops.
            if !(graph is any EdgeListGraph) { edges = [] }
            for (source, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                contracted.beginEditing(source)
                for edge in graph.outgoingEdges(of: vertex) {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let destination = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    guard let neighbor = index[destination], !cancellation.hasRunOut, neighbor != source else { continue }
                    guard let weight = linkWeight(edge) else { return nil }
                    if source < neighbor { edges?.append(edge) }
                    incidences?.append(edge)
                    contracted.add(weight, to: neighbor, from: source)
                }
                contracted.endEditing(source)
            }
            return contracted
        }

        /// Performs one minimum cut phase: maximum adjacency ordering.
        ///
        /// Returns the positions of the last two vertices (s, t) in the ordering and the cut-of-the-phase weight.
        @inlinable
        func minimumCutPhase(
            vertices: [Vertex],
            contracted: ContractedGraph,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> (s: Int, t: Int, cutWeight: Total)? {
            // The first listed vertex always starts the phase. Only the last
            // vertex is removed by contraction, so the first stays active.
            let current = 0
            observation?.receive(.vertexAdded(.init(vertex: vertices[current], weight: .zero)))
            guard !cancellation.hasRunOut else { return nil }

            var candidates = Candidates(contracted.activeVertices, except: current, count: vertices.count, linkCount: contracted.linkCount)
            candidates.add(contracted.adjacency[current])

            var s = current
            var t = current
            var cutOfPhaseWeight = Total.zero
            while !candidates.isEmpty {
                guard !cancellation.hasRunOut else { return nil }
                let next = candidates.removeFirst()
                guard !cancellation.hasRunOut else { return nil }

                s = t
                t = next.vertex
                cutOfPhaseWeight = next.weight
                observation?.receive(.vertexAdded(.init(vertex: vertices[t], weight: next.weight.clamped)))
                guard !cancellation.hasRunOut else { return nil }
                candidates.add(contracted.adjacency[t])
            }

            return (s, t, cutOfPhaseWeight)
        }

        /// Merges vertex t into vertex s in the contracted graph.
        @inlinable
        func mergeVertices(s: Int, t: Int, in contracted: inout ContractedGraph) {
            let links = contracted.adjacency[t]
            contracted.adjacency[t] = []

            // Combine adjacency: for each neighbor of t, add its weight to s's neighbor
            contracted.beginEditing(s)
            for (neighbor, weight) in links where neighbor != s {
                contracted.add(weight, to: neighbor, from: s)
            }
            contracted.endEditing(s)
            contracted.adjacency[s].removeAll { $0.neighbor == t }

            // Point each neighbor of t at s instead
            for (neighbor, weight) in links where neighbor != s {
                // Rows can be one-sided, so a neighbor may hold no link back to t.
                let toS = contracted.adjacency[neighbor].firstIndex { $0.neighbor == s }
                let toT = contracted.adjacency[neighbor].firstIndex { $0.neighbor == t }
                if let toS {
                    contracted.adjacency[neighbor][toS].weight += weight
                    if let toT { contracted.adjacency[neighbor].remove(at: toT) }
                } else if let toT {
                    contracted.adjacency[neighbor][toT] = (s, .zero + weight)
                } else {
                    contracted.adjacency[neighbor].append((s, .zero + weight))
                }
            }

            // Merge members
            contracted.members[s] += contracted.members[t]
            contracted.members[t] = []

            // Remove t from active vertices
            contracted.activeVertices.removeAll { $0 == t }
        }
    }

    extension StoerWagner.VertexAddition: Sendable where Graph.VertexDescriptor: Sendable, Weight: Sendable {}
    extension StoerWagner.PhaseCompletion: Sendable where Weight: Sendable {}
    extension StoerWagner.VertexMerge: Sendable where Graph.VertexDescriptor: Sendable {}
    extension StoerWagner.Event: Sendable where Graph.VertexDescriptor: Sendable, Weight: Sendable {}

    extension RelaxationDistance {
        /// The value to report to observers. A sum that does not fit an integer type becomes the largest value of that type.
        @inlinable
        var clamped: Weight {
            guard wraps != 0, let type = Weight.self as? any FixedWidthInteger.Type, let largest = type.max as? Weight else { return value }
            return largest
        }
    }
#endif
