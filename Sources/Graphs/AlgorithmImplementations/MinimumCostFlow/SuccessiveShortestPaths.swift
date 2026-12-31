#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Successive Shortest Paths algorithm for computing minimum cost flow.
    ///
    /// The algorithm repeatedly finds the minimum cost augmenting path from source to sink
    /// in the residual graph, then augments as much flow as possible along that path. Because
    /// it always chooses the cheapest available path, the result is optimal.
    ///
    /// Dijkstra's algorithm finds the paths. Vertex potentials keep the costs that it sees from
    /// being negative. If an edge has a negative cost, the first search is SPFA (Shortest Path Faster
    /// Algorithm / Bellman-Ford with a queue). SPFA runs every search when shifting the costs could
    /// lose precision, including for most fractional costs and for custom numeric types.
    /// For finite Float and Double prices, the search uses a common unit when possible
    /// and keeps extra precision for prices too far apart to share a machine word.
    ///
    /// An internal residual graph is maintained with forward edges (from the original graph)
    /// and backward edges (at negated cost) so the algorithm can reroute previously committed
    /// flow to find a globally cheaper solution.
    ///
    /// - Complexity: O((V + E) log(E + 2)) per Dijkstra search, with V vertices and E edges.
    ///   The number of augmentations is at most the total flow for integer capacities.
    ///   Each SPFA call takes O(V · E) relaxations. When potentials are unavailable,
    ///   checking an improved distance for a cycle takes up to V additional steps.
    ///
    /// - Note: Assumes no negative-cost cycles in the original graph. Negative cost edges are
    ///   supported, but negative cycles would cause SPFA to loop indefinitely. In an undirected
    ///   graph, an edge with a negative cost is such a cycle.
    public struct SuccessiveShortestPaths<
        Graph: IncidenceGraph & VertexListGraph,
        Value: AdditiveArithmetic & Comparable & SignedNumeric
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// A definition of how to extract each edge's capacity.
        @usableFromInline
        let capacityCost: CostDefinition<Graph, Value>

        /// A definition of how to extract each edge's per-unit-flow cost.
        @usableFromInline
        let unitCost: CostDefinition<Graph, Value>

        /// Creates a new Successive Shortest Paths algorithm.
        ///
        /// - Parameters:
        ///   - capacity: A definition of how to extract each edge's capacity.
        ///   - unitCost: A definition of how to extract each edge's per-unit-flow cost.
        @inlinable
        public init(capacity: CostDefinition<Graph, Value>, unitCost: CostDefinition<Graph, Value>) {
            self.capacityCost = capacity
            self.unitCost = unitCost
        }

        /// Computes the minimum cost flow using Successive Shortest Paths.
        ///
        /// - Parameters:
        ///   - source: The source vertex.
        ///   - sink: The sink vertex.
        ///   - demand: The required flow amount, or `nil` for minimum cost maximum flow.
        ///   - graph: The flow network graph.
        ///   - observation: An optional observation to observe algorithm progress.
        /// - Returns: The minimum cost flow result.
        @inlinable
        public func minimumCostFlow(
            from source: Vertex,
            to sink: Vertex,
            demand: Value?,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MinimumCostFlowResult<Vertex, Edge, Value> {
            guard source != sink else {
                let feasible = !graph.hasRunOut && (demand.map { $0 <= .zero } ?? true)
                return MinimumCostFlowResult(flowValue: .zero, totalCost: .zero, edgeFlows: [:], isFeasible: feasible)
            }

            var network = ResidualNetwork(graph: graph, source: source, sink: sink, capacityCost: capacityCost)
            let cancellation = network.cancellation
            var costs: [Value] = []
            costs.reserveCapacity(network.originals.count)
            var edgeFlows: [Edge: Value] = [:]
            edgeFlows.reserveCapacity(network.originals.count)
            for edge in network.originals {
                guard !cancellation.hasRunOut else { break }
                costs.append(unitCost.costToExplore(edge, graph))
                guard !cancellation.hasRunOut else { break }
                edgeFlows[edge] = .zero
            }
            var queued = QueuedFlowSearch(costs: costs, in: network)
            var usePotentials = queued.canUsePotentials && !costs.contains { $0 < .zero }
            var search: ReducedCostSearch<Value>?
            var totalFlow = FlowTotal<Value>()
            var remaining = demand.map { FlowTotal($0) }
            var totalCost = FlowCost<Value>()

            while !cancellation.hasRunOut {
                let limit = remaining?.rounded(down: true)
                guard limit.map({ $0 > .zero }) ?? true else { break }
                observation?.receive(.pathSearchStarted(.init(source: source, sink: sink)))
                guard !cancellation.hasRunOut else { break }
                if search == nil, usePotentials {
                    search = ReducedCostSearch(costs: costs, vertexCount: network.vertices.count, distances: queued.distances)
                }
                let path: (arcs: [Int], bottleneck: Value)
                let unitCost: RelaxationDistance<Value>?
                if search != nil {
                    guard let found = search?.cheapestAugmentingPath(in: network) else { break }
                    path = (found.arcs, found.bottleneck)
                    unitCost = found.unitCost
                } else {
                    guard let found = queued.cheapestAugmentingPath(in: network) else { break }
                    path = found
                    unitCost = queued.unitCost(at: network.sink)
                }
                usePotentials = queued.canUsePotentials
                let amount = limit.map { min(path.bottleneck, $0) } ?? path.bottleneck

                observation?.receive(
                    .pathAugmentationStarted(
                        .init(
                            edges: path.arcs.map(network.forwardEdge),
                            flow: amount
                        )
                    )
                )
                network.augment(path.arcs, by: amount) { edge, _, forward in
                    let flow = ResidualNetwork<Vertex, Edge, Value>.record(amount, forward: forward, in: &edgeFlows[edge, default: .zero])
                    guard !cancellation.hasRunOut else { return }
                    observation?.receive(.flowUpdated(.init(edge: edge, flow: flow)))
                }
                guard !cancellation.hasRunOut else { break }
                totalFlow += amount
                remaining? += -amount
                if let unitCost {
                    totalCost.add(unitCost, times: amount)
                } else {
                    // Rounding a path price before multiplying it can erase a
                    // small charge that survives cancellation across shipments.
                    for arc in path.arcs {
                        guard !cancellation.hasRunOut else { break }
                        let price = costs[arc / 2]
                        totalCost.add(RelaxationDistance(arc.isMultiple(of: 2) ? price : -price), times: amount)
                    }
                    guard !cancellation.hasRunOut else { break }
                }
                observation?.receive(.iterationCompleted(.init(totalFlow: totalFlow.rounded(), totalCost: totalCost.nearestValue)))
            }

            // Cancellation can split an augmentation between two edge updates.
            // Only a finished search can report a flow, even for an unmet demand.
            guard !cancellation.hasRunOut else {
                return .init(flowValue: .zero, totalCost: .zero, edgeFlows: [:], isFeasible: false)
            }
            guard let cost = totalCost.exactValue else { preconditionFailure("The total cost does not fit the value type") }
            return MinimumCostFlowResult(
                flowValue: totalFlow.rounded(),
                totalCost: cost,
                edgeFlows: edgeFlows,
                isFeasible: remaining.map { $0.rounded(down: true) <= .zero } ?? true
            )
        }
    }

    // A unit cost can span several words. Multiplying it by a capacity needs
    // one more word, even if later augmentations bring the total back to zero.
    // For N-bit integers the exact total is subtotal + high * 2^N. The high part
    // needs at most one path sum since the total flow fits in Value.
    // Floating-point charges move to a wider sum if a product can lose bits
    // or the running total approaches the limit of Value.
    @usableFromInline
    struct FlowCost<Value: SignedNumeric & Comparable> {
        @usableFromInline var subtotal = FlowTotal<Value>()
        @usableFromInline var products = FlowProductSum()
        @usableFromInline var high = RelaxationDistance<Value>.zero

        @inlinable init() {}

        @inlinable
        mutating func add(_ cost: RelaxationDistance<Value>, times amount: Value) {
            guard Value.self != Double.self, Value.self != Float.self, let integer = cost.value as? any FixedWidthInteger else {
                if let type = Value.self as? any BinaryFloatingPoint.Type {
                    addCharge(cost.value, times: amount, as: type)
                } else {
                    subtotal += cost.value * amount
                }
                return
            }
            addProduct(integer, times: amount)
            // Each wrap of the unit cost contributes one complete high word
            // per unit of flow. Double in the wider type to avoid narrowing
            // either the path's wrap count or the capacity.
            var count = cost.wraps.magnitude
            guard count > 0 else { return }
            var term = RelaxationDistance(cost.wraps < 0 ? -amount : amount)
            while true {
                if !count.isMultiple(of: 2) { high += term }
                count /= 2
                if count == 0 { break }
                term += term
            }
        }

        @inlinable
        mutating func addCharge<Number: BinaryFloatingPoint>(_ price: Value, times amount: Value, as _: Number.Type) {
            guard let rate = price as? Number, let units = amount as? Number, let previous = subtotal.high as? Number else {
                preconditionFailure("Cost and flow types must match")
            }
            guard Number.significandBitCount < UInt64.bitWidth, rate.isFinite, units.isFinite else {
                products = FlowProductSum()
                subtotal += price * amount
                return
            }
            guard previous.isFinite, rate != 0, units != 0 else { return }
            if products.isEmpty {
                // Leave room for a carry. A product with p fraction bits per
                // operand can need 2p + 1 places below its leading bit. At
                // this threshold even the last place fits in a subnormal,
                // so a fused multiply-add recovers the rounding error.
                let limit = Number.greatestFiniteMagnitude / 4
                let charge = rate * units
                let threshold = 2 * Number.leastNormalMagnitude / Number.ulpOfOne
                if previous.magnitude <= limit, charge.magnitude <= limit, charge.magnitude >= threshold {
                    subtotal += price * amount
                    let error = (-charge).addingProduct(rate, units)
                    if error != 0, let remainder = error as? Value { subtotal += remainder }
                    return
                }
                products = expanded(as: Number.self)
            }
            products.add(rate, times: units)
        }

        @inlinable
        func isCheaper(than other: Self, as type: any BinaryFloatingPoint.Type) -> Bool {
            if products.isEmpty && other.products.isEmpty {
                if subtotal.low.isEmpty && other.subtotal.low.isEmpty { return subtotal.high < other.subtotal.high }
                let left = subtotal.rounded()
                let right = other.subtotal.rounded()
                if left != right { return left < right }
                var difference = subtotal
                difference += -other.subtotal.high
                for part in other.subtotal.low { difference += -part }
                return difference.rounded() < .zero
            }
            // An explicit infinity is larger than every finite path, even a
            // finite path whose rounded value would also be infinity.
            if products.isEmpty, subtotal.high - subtotal.high != .zero { return subtotal.high < .zero }
            if other.products.isEmpty, other.subtotal.high - other.subtotal.high != .zero { return other.subtotal.high > .zero }
            return expanded(as: type).isLess(than: other.expanded(as: type))
        }

        @inlinable
        func expanded<Number: BinaryFloatingPoint>(as _: Number.Type) -> FlowProductSum {
            guard products.isEmpty, let leading = subtotal.high as? Number else { return products }
            var sum = FlowProductSum()
            sum.add(leading, times: 1)
            for case let part as Number in subtotal.low { sum.add(part, times: 1) }
            return sum
        }

        @inlinable
        mutating func addProduct<Integer: FixedWidthInteger>(_ cost: Integer, times amount: Value) {
            guard let factor = amount as? Integer, let previous = subtotal.rounded() as? Integer else {
                preconditionFailure("Cost and flow types must match")
            }
            let product = cost.multipliedFullWidth(by: factor)
            let sum = previous &+ Integer(truncatingIfNeeded: product.low)
            guard let lower = sum as? Value, let upper = product.high as? Value else {
                preconditionFailure("Product and cost types must match")
            }
            subtotal = FlowTotal(lower)
            high += RelaxationDistance(upper)
            // The product's low word is unsigned. Adding it to a signed
            // accumulator can only decrease the low word by crossing its maximum.
            if sum < previous { high += RelaxationDistance(1) }
        }

        @inlinable var exactValue: Value? {
            guard high == .zero else { return nil }
            if !products.isEmpty, let type = Value.self as? any BinaryFloatingPoint.Type {
                return products.rounded(as: type) as? Value
            }
            return subtotal.rounded()
        }

        @inlinable var nearestValue: Value {
            if let value = exactValue { return value }
            guard let type = Value.self as? any FixedWidthInteger.Type,
                let bound = (high < .zero ? type.min : type.max) as? Value
            else { preconditionFailure("Only integer totals need a bound") }
            return bound
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension SuccessiveShortestPaths {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// Details about a minimum-cost augmenting-path search.
    public struct PathSearch {
        /// The search source.
        public let source: Vertex
        /// The search sink.
        public let sink: Vertex

        /// Creates path-search details.
        @inlinable
        init(source: Vertex, sink: Vertex) {
            self.source = source
            self.sink = sink
        }
    }

    /// Details about an augmenting path before flow is pushed through it.
    public struct PathAugmentation {
        /// The path's original edges, with `nil` for backward residual edges.
        public let edges: [Edge?]
        /// The flow to push through the path.
        public let flow: Value

        /// Creates path-augmentation details.
        @inlinable
        init(edges: [Edge?], flow: Value) {
            self.edges = edges
            self.flow = flow
        }
    }

    /// Details about an original edge flow update.
    public struct FlowUpdate {
        /// The updated original edge.
        public let edge: Edge
        /// The new total flow for this descriptor across all its occurrences.
        public let flow: Value

        /// Creates flow-update details.
        @inlinable
        init(edge: Edge, flow: Value) {
            self.edge = edge
            self.flow = flow
        }
    }

    /// Cumulative totals after one augmentation iteration.
    public struct IterationCompletion {
        /// The cumulative flow.
        public let totalFlow: Value
        /// The cumulative cost. Intermediate integer totals outside the range of
        /// `Value` are reported at the nearest bound until they fit again.
        /// Floating-point totals can report infinity and later return to range.
        public let totalCost: Value

        /// Creates iteration-completion details.
        @inlinable
        init(totalFlow: Value, totalCost: Value) {
            self.totalFlow = totalFlow
            self.totalCost = totalCost
        }
    }

    /// An event emitted synchronously while Successive Shortest Paths advances.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A minimum-cost augmenting-path search started.
        case pathSearchStarted(PathSearch)
        /// Flow augmentation along a path started.
        case pathAugmentationStarted(PathAugmentation)
        /// Flow was updated on an original edge.
        case flowUpdated(FlowUpdate)
        /// An augmentation iteration completed.
        case iterationCompleted(IterationCompletion)
    }

    /// Typed selectors for Successive Shortest Paths events.
    public enum EventCases {
        /// Selects minimum-cost path searches as they start.
        public static var pathSearchStarted: AlgorithmEventCase<Event, PathSearch> {
            .init {
                guard case .pathSearchStarted(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects path augmentations as they start.
        public static var pathAugmentationStarted: AlgorithmEventCase<Event, PathAugmentation> {
            .init {
                guard case .pathAugmentationStarted(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects original edge flow updates.
        public static var flowUpdated: AlgorithmEventCase<Event, FlowUpdate> {
            .init {
                guard case .flowUpdated(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects completed augmentation iterations.
        public static var iterationCompleted: AlgorithmEventCase<Event, IterationCompletion> {
            .init {
                guard case .iterationCompleted(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension SuccessiveShortestPaths.PathSearch: Sendable where Graph.VertexDescriptor: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension SuccessiveShortestPaths.PathAugmentation: Sendable where Graph.EdgeDescriptor: Sendable, Value: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension SuccessiveShortestPaths.FlowUpdate: Sendable where Graph.EdgeDescriptor: Sendable, Value: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension SuccessiveShortestPaths.IterationCompletion: Sendable where Value: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension SuccessiveShortestPaths.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Value: Sendable {}
