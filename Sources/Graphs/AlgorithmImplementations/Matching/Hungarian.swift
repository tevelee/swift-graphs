#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import HeapModule

    /// Finds a maximum matching of a bipartite graph with the least total cost, which solves the assignment problem.
    ///
    /// The matching has as many pairs as possible, and no other matching of that size costs less. A pair that raises the
    /// total is still included when it adds to the number of pairs.
    ///
    /// This is the variant of the Hungarian algorithm by Jonker and Volgenant, adapted to sparse graphs. It adds one left
    /// vertex at a time along a cheapest alternating path, which it finds with Dijkstra's algorithm on costs shifted by
    /// vertex potentials.
    ///
    /// Edge costs may be signed or unsigned, and maximizing can use the smallest signed integer. The search
    /// compares sums of fixed-width integers, `Float` and `Double` exactly, even when a sum does not fit the cost type.
    ///
    /// - Precondition: All costs are finite.
    /// - Complexity: O(V × E log V) at worst. A search usually ends after a small part of the graph.
    public struct Hungarian<
        Graph: BipartiteGraph & IncidenceGraph,
        Cost: Numeric & Comparable
    > where Graph.VertexDescriptor: Hashable {
        /// An event emitted synchronously while the algorithm advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex of the left partition was examined while looking for a cheapest alternating path.
            case vertexExamined(Vertex)
            /// An edge was examined while looking for a cheapest alternating path.
            case edgeExamined(Edge)
            /// The matched and unmatched edges of an alternating path were exchanged.
            ///
            /// An odd number of edges adds a pair. An even number gives the partner of one left vertex to another.
            case alternatingPathFound([Edge])
        }

        /// The cost of matching the endpoints of an edge.
        public let cost: CostDefinition<Graph, Cost>
        @usableFromInline let maximizing: Bool

        /// Creates the algorithm.
        ///
        /// - Parameter cost: The cost of matching the endpoints of an edge. It can be negative but must be finite.
        @inlinable
        public init(cost: CostDefinition<Graph, Cost>) {
            self.init(cost: cost, maximizing: false)
        }

        @inlinable
        init(cost: CostDefinition<Graph, Cost>, maximizing: Bool) {
            self.cost = cost
            self.maximizing = maximizing
        }
    }

    extension Hungarian: MatchingAlgorithm {
        /// Finds a maximum matching with the least total cost or greatest total value.
        ///
        /// - Parameters:
        ///   - graph: The bipartite graph to find the matching in. Its edges can point in either direction.
        ///   - observation: An optional algorithm observation.
        /// - Returns: The matching, whose edges identify the chosen one of several parallel edges.
        @inlinable
        public func maximumMatching(in graph: Graph, observation: AlgorithmObservation<Event>?) -> MatchingResult<Vertex, Edge> {
            let partitions = MatchingPartitions(graph)
            let costs = AssignmentCosts(graph: graph, partitions: partitions, cost: cost, maximizing: maximizing)
            // Machine words are much faster than sums that track overflow.
            if let words = costs.words {
                return matching(of: AssignmentSearch(costs, amounts: words), partitions: partitions, observation: observation)
            }
            if Cost.Magnitude.self is any BinaryInteger.Type {
                let amounts = costs.amounts.lazy.map { Amount(RelaxationDistance($0.magnitude), negative: $0.negative) }
                return matching(of: AssignmentSearch(costs, amounts: amounts), partitions: partitions, observation: observation)
            }
            if let type = Cost.Magnitude.self as? any BinaryFloatingPoint.Type,
                let result = matching(costs, as: type, partitions: partitions, observation: observation)
            {
                return result
            }
            return matching(of: AssignmentSearch(costs, amounts: costs.amounts), partitions: partitions, observation: observation)
        }

        @inlinable
        func matching<Sum>(
            of assignment: AssignmentSearch<Graph, Cost, Sum>,
            partitions: MatchingPartitions<Vertex>,
            observation: AlgorithmObservation<Event>?
        ) -> MatchingResult<Vertex, Edge> {
            var search = assignment
            for person in search.left.indices {
                guard !search.cancellation.hasRunOut else { break }
                search.match(person, observation: observation)
            }
            guard !search.cancellation.hasRunOut else { return .empty }
            return MatchingResult(pairs: search.pairs, partitions: partitions)
        }
    }

    /// A signed sum. Reduced costs can cross zero, even when every input cost is unsigned.
    @usableFromInline
    struct Amount<Magnitude: AdditiveArithmetic & Comparable>: AdditiveArithmetic, Comparable {
        @usableFromInline let magnitude: Magnitude
        @usableFromInline let negative: Bool

        @inlinable
        init(_ magnitude: Magnitude, negative: Bool) {
            self.magnitude = magnitude
            self.negative = negative && magnitude != .zero
        }

        @inlinable
        static var zero: Self { Self(.zero, negative: false) }

        @inlinable
        static func + (lhs: Self, rhs: Self) -> Self {
            if lhs.negative == rhs.negative {
                return Self(lhs.magnitude + rhs.magnitude, negative: lhs.negative)
            }
            if lhs.magnitude >= rhs.magnitude {
                return Self(lhs.magnitude - rhs.magnitude, negative: lhs.negative)
            }
            return Self(rhs.magnitude - lhs.magnitude, negative: rhs.negative)
        }

        @inlinable
        static func - (lhs: Self, rhs: Self) -> Self {
            lhs + Self(rhs.magnitude, negative: !rhs.negative)
        }

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            if lhs.negative != rhs.negative { return lhs.negative }
            return lhs.negative ? lhs.magnitude > rhs.magnitude : lhs.magnitude < rhs.magnitude
        }
    }

    /// The edges between the two sides and their costs, each read once from the graph.
    @usableFromInline
    struct AssignmentCosts<Graph: BipartiteGraph & IncidenceGraph, Cost: Numeric & Comparable>
    where Graph.VertexDescriptor: Hashable {
        @usableFromInline let left: [Graph.VertexDescriptor]
        @usableFromInline let right: [Graph.VertexDescriptor]
        /// The edges of each left vertex as positions in `edges`, oriented from left to right.
        @usableFromInline let candidates: [[Int]]
        @usableFromInline let edges: [(edge: Graph.EdgeDescriptor, right: Int)]
        @usableFromInline let amounts: [Amount<Cost.Magnitude>]

        @inlinable
        init(graph: Graph, partitions: MatchingPartitions<Graph.VertexDescriptor>, cost: CostDefinition<Graph, Cost>, maximizing: Bool) {
            left = partitions.left
            let leftIndex = partitions.leftIndex
            var rightIndex: [Graph.VertexDescriptor: Int] = [:]
            var right: [Graph.VertexDescriptor] = []
            var candidates = Array(repeating: [Int](), count: left.count)
            var edges: [(edge: Graph.EdgeDescriptor, right: Int)] = []
            var amounts: [Amount<Cost.Magnitude>] = []
            graph.forEachMatchingCandidate(in: partitions) { person, target, edge, _ in
                guard leftIndex[target] == nil, !partitions.cancellation.hasRunOut else { return }
                let position = rightIndex[target] ?? right.count
                if position == right.count {
                    rightIndex[target] = position
                    right.append(target)
                }
                guard !partitions.cancellation.hasRunOut else { return }
                let value = cost.costToExplore(edge, graph)
                candidates[person].append(edges.count)
                edges.append((edge, position))
                amounts.append(Amount(value.magnitude, negative: (value < .zero) != maximizing))
            }
            self.right = right
            self.candidates = candidates
            self.edges = edges
            self.amounts = amounts
        }

        /// The costs as machine words, or `nil` if a sum of them might not fit.
        ///
        /// An alternating path has fewer than two edges for each left vertex. A potential is the difference of two path costs,
        /// and the search never adds up more than two paths and two potentials. No sum exceeds 16 · left vertices · widest cost.
        @inlinable
        var words: [Amount<UInt>]? {
            guard Cost.Magnitude.self is any BinaryInteger.Type else { return nil }
            var words: [Amount<UInt>] = []
            words.reserveCapacity(amounts.count)
            var widest: UInt = 0
            for amount in amounts {
                guard let integer = amount.magnitude as? any BinaryInteger, let word = UInt(exactly: integer) else { return nil }
                widest = max(widest, word)
                words.append(Amount(word, negative: amount.negative))
            }
            return widest.multipliedReportingOverflow(by: 16 * UInt(left.count)).overflow ? nil : words
        }
    }

    /// The cheapest matching of the left vertices considered so far.
    @usableFromInline
    struct AssignmentSearch<
        Graph: BipartiteGraph & IncidenceGraph,
        Cost: Numeric & Comparable,
        Sum: AdditiveArithmetic & Comparable
    >
    where Graph.VertexDescriptor: Hashable {
        @usableFromInline
        struct Candidate {
            @usableFromInline let edge: Graph.EdgeDescriptor
            @usableFromInline let right: Int
            @usableFromInline let cost: Amount<Sum>

            @inlinable
            init(edge: Graph.EdgeDescriptor, right: Int, cost: Amount<Sum>) {
                self.edge = edge
                self.right = right
                self.cost = cost
            }
        }

        /// A cost in which leaving a vertex without a partner outweighs every sum of edge costs.
        @usableFromInline
        struct Price: AdditiveArithmetic, Comparable {
            @usableFromInline var unmatched = 0
            @usableFromInline var cost: Amount<Sum>

            @inlinable
            init(unmatched: Int = 0, cost: Amount<Sum>) {
                self.unmatched = unmatched
                self.cost = cost
            }

            @inlinable
            static var zero: Self { Self(cost: .zero) }
            @inlinable
            static func + (lhs: Self, rhs: Self) -> Self { Self(unmatched: lhs.unmatched + rhs.unmatched, cost: lhs.cost + rhs.cost) }
            @inlinable
            static func - (lhs: Self, rhs: Self) -> Self { Self(unmatched: lhs.unmatched - rhs.unmatched, cost: lhs.cost - rhs.cost) }
            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.unmatched == rhs.unmatched ? lhs.cost < rhs.cost : lhs.unmatched < rhs.unmatched
            }
        }

        @usableFromInline
        struct QueueItem: Comparable {
            @usableFromInline let distance: Price
            @usableFromInline let right: Int

            @inlinable
            init(distance: Price, right: Int) {
                self.distance = distance
                self.right = right
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.distance < rhs.distance }
            @inlinable
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.distance == rhs.distance }
        }

        /// Where an alternating path can end.
        @usableFromInline
        enum Goal {
            /// At a right vertex without a partner, which adds a pair.
            case free(right: Int)
            /// At a left vertex, which gives up its partner.
            case dropped(left: Int)
        }

        @usableFromInline let cancellation = GraphCancellation(Graph.self)
        @usableFromInline let left: [Graph.VertexDescriptor]
        @usableFromInline let right: [Graph.VertexDescriptor]
        /// The edges of each left vertex, oriented from left to right.
        @usableFromInline let candidates: [[Candidate]]
        /// The chosen edge of each left vertex.
        @usableFromInline var chosen: [Candidate?]
        /// The partner of each right vertex.
        @usableFromInline var partner: [Int?]
        /// The potential of each right vertex. Subtracting potentials keeps the costs along matched paths from being negative.
        @usableFromInline var potential: [Price]

        /// The cheapest known way to each right vertex in the current search. Entries are cleared after each search.
        @usableFromInline var reached: [(distance: Price, left: Int, candidate: Candidate)?]
        @usableFromInline var isFinal: [Bool]
        @usableFromInline var finished: [Int] = []

        @inlinable
        init(_ costs: AssignmentCosts<Graph, Cost>, amounts: some RandomAccessCollection<Amount<Sum>>) {
            left = costs.left
            right = costs.right
            let amounts = Array(amounts)
            candidates = costs.candidates.map { row in
                row.map { Candidate(edge: costs.edges[$0].edge, right: costs.edges[$0].right, cost: amounts[$0]) }
            }
            chosen = Array(repeating: nil, count: left.count)
            partner = Array(repeating: nil, count: right.count)
            potential = Array(repeating: .zero, count: right.count)
            reached = Array(repeating: nil, count: right.count)
            isFinal = Array(repeating: false, count: right.count)
        }

        @inlinable
        var pairs: [(left: Graph.VertexDescriptor, right: Graph.VertexDescriptor, edge: Graph.EdgeDescriptor)] {
            var result: [(Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.EdgeDescriptor)] = []
            for person in chosen.indices {
                guard let candidate = chosen[person] else { continue }
                result.append((left[person], right[candidate.right], candidate.edge))
            }
            return result
        }

        /// Adds a left vertex to the ones considered, along a cheapest alternating path from it.
        ///
        /// The path ends at a free right vertex. If there is none, the path ends at the left vertex that is cheapest to
        /// leave without a partner, which can be the added one.
        @inlinable
        mutating func match(_ root: Int, observation: AlgorithmObservation<Hungarian<Graph, Cost>.Event>?) {
            var queue = Heap<QueueItem>()
            var touched: [Int] = []
            finished.removeAll(keepingCapacity: true)
            var goal = (distance: Price(unmatched: 1, cost: .zero), end: Goal.dropped(left: root))

            func expand(_ person: Int, offset: Price) {
                observation?.receive(.vertexExamined(left[person]))
                for candidate in candidates[person] {
                    guard !cancellation.hasRunOut else { return }
                    guard !isFinal[candidate.right] else { continue }
                    observation?.receive(.edgeExamined(candidate.edge))
                    let distance = Price(cost: candidate.cost) - potential[candidate.right] + offset
                    guard distance < goal.distance else { continue }
                    if let known = reached[candidate.right] {
                        guard distance < known.distance else { continue }
                    } else {
                        touched.append(candidate.right)
                    }
                    reached[candidate.right] = (distance, person, candidate)
                    if partner[candidate.right] == nil {
                        goal = (distance, .free(right: candidate.right))
                    } else {
                        queue.insert(QueueItem(distance: distance, right: candidate.right))
                    }
                }
            }

            expand(root, offset: .zero)
            while !cancellation.hasRunOut, let item = queue.popMin(), item.distance < goal.distance {
                guard !isFinal[item.right], let person = partner[item.right], let current = chosen[person] else { continue }
                isFinal[item.right] = true
                finished.append(item.right)
                // Giving up the current partner takes back its cost.
                let offset = item.distance + potential[item.right] - Price(cost: current.cost)
                let withoutPartner = offset + Price(unmatched: 1, cost: .zero)
                if withoutPartner < goal.distance { goal = (withoutPartner, .dropped(left: person)) }
                expand(person, offset: offset)
            }

            guard !cancellation.hasRunOut else { return }
            for job in finished {
                if let distance = reached[job]?.distance { potential[job] += distance - goal.distance }
                isFinal[job] = false
            }
            exchange(endingAt: goal.end, observation: observation)
            for job in touched { reached[job] = nil }
        }

        /// Exchanges the matched and unmatched edges of the path that was found.
        @inlinable
        mutating func exchange(endingAt goal: Goal, observation: AlgorithmObservation<Hungarian<Graph, Cost>.Event>?) {
            var path: [Graph.EdgeDescriptor]? = observation == nil ? nil : []
            var next: Int?
            switch goal {
                case .free(let job):
                    next = job
                case .dropped(let person):
                    guard let current = chosen[person] else { return }
                    path?.append(current.edge)
                    chosen[person] = nil
                    next = current.right
            }
            while let job = next, let (_, person, candidate) = reached[job] {
                path?.append(candidate.edge)
                let previous = chosen[person]
                if let previous { path?.append(previous.edge) }
                chosen[person] = candidate
                partner[job] = person
                next = previous?.right
            }
            guard !cancellation.hasRunOut, let path else { return }
            observation?.receive(.alternatingPathFound(path.reversed()))
        }
    }

    extension Hungarian {
        /// Chooses the least total cost among maximum-cardinality matchings.
        @inlinable
        public static func minimizing(_ cost: CostDefinition<Graph, Cost>) -> Self { .init(cost: cost) }

        /// Chooses the greatest total value among maximum-cardinality matchings.
        @inlinable
        public static func maximizing(_ value: CostDefinition<Graph, Cost>) -> Self { .init(cost: value, maximizing: true) }
    }

    extension MatchingAlgorithm {
        /// Creates the Hungarian algorithm, which finds a maximum matching with the least total cost.
        ///
        /// ```swift
        /// let assignment = shifts.maximumMatching(using: .hungarian(minimizing: .property(\.cost)))
        /// ```
        ///
        /// - Parameter cost: The cost of matching the endpoints of an edge. It can be negative but must be finite.
        /// - Returns: A matching algorithm. The number of pairs counts first, then their total cost.
        @inlinable
        public static func hungarian<Graph, Cost>(
            minimizing cost: CostDefinition<Graph, Cost>
        ) -> Self where Self == Hungarian<Graph, Cost> {
            .minimizing(cost)
        }

        /// Creates the Hungarian algorithm, which finds a maximum matching with the greatest total value.
        ///
        /// - Parameter value: The value of matching the endpoints of an edge. It can be negative but must be finite.
        /// - Returns: A matching algorithm. The number of pairs counts first, then their total value.
        @inlinable
        public static func hungarian<Graph, Value>(
            maximizing value: CostDefinition<Graph, Value>
        ) -> Self where Self == Hungarian<Graph, Value> {
            .maximizing(value)
        }
    }

    extension Hungarian.Event: VertexExaminedEvent, EdgeExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Hungarian {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// Typed selectors for events of the Hungarian algorithm.
    public enum EventCases {
        /// Selects examined vertices.
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
            .vertexExamined
        }
        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
        }
        /// Selects exchanged alternating paths.
        public static var alternatingPathFound: AlgorithmEventCase<Event, [Edge]> {
            .init {
                guard case .alternatingPathFound(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Hungarian.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}
