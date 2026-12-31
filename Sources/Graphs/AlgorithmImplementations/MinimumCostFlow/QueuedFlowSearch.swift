#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import DequeModule

    /// Queue-based Bellman–Ford allows negative costs on backward residual arcs.
    @usableFromInline
    struct QueuedFlowSearch<Value: SignedNumeric & Comparable> {
        @usableFromInline let costs: [Value]
        @usableFromInline let scale: Scale

        @usableFromInline
        enum Scale {
            case native
            case units([Int64])
            case wide(any BinaryFloatingPoint.Type)
            case custom
        }

        @inlinable var canUsePotentials: Bool {
            if case .native = scale { return true }
            return false
        }

        // Only one set of labels is populated. Ordinary labels can become Dijkstra potentials.
        @usableFromInline var distances: [RelaxationDistance<Value>?] = []
        @usableFromInline var scaled: [RelaxationDistance<Int64>?] = []
        @usableFromInline var prices: [FlowCost<Value>?] = []
        @usableFromInline var parents: [Int] = []
        @usableFromInline var queued: [Bool] = []
        @usableFromInline var queue: Deque<Int> = []

        @inlinable
        init<Vertex, Edge>(costs: [Value], in network: ResidualNetwork<Vertex, Edge, Value>) {
            self.costs = costs
            if Value.self is any FixedWidthInteger.Type {
                scale = .native
            } else if let type = Value.self as? any BinaryFloatingPoint.Type {
                let initial = Self.scale(for: costs, as: type)
                // A backward arc can open only between vertices reached by an
                // earlier shipment. An unreachable tail stays unreachable.
                if case .wide = initial, !network.cancellation.hasRunOut, let (reached, _) = network.reachableFromSource() {
                    var active = costs
                    var changed = false
                    for index in costs.indices where costs[index] != .zero {
                        let arc = 2 * index
                        if !reached[network.destination[arc + 1]] || network.capacity[arc] == .zero {
                            active[index] = .zero
                            changed = true
                        }
                    }
                    scale = changed ? Self.scale(for: active, as: type) : initial
                } else {
                    scale = initial
                }
            } else {
                scale = .custom
            }
        }

        /// A path price in the caller's units, or nil to charge the individual
        /// arcs when rounding to Value could discard part of the price.
        @inlinable
        func unitCost(at sink: Int) -> RelaxationDistance<Value>? {
            distances.isEmpty ? nil : distances[sink]
        }

        @inlinable
        static func scale<Number: BinaryFloatingPoint>(for costs: [Value], as _: Number.Type) -> Scale {
            guard let values = costs as? [Number] else { preconditionFailure("Cost and flow types must match") }
            let fallback = Number.significandBitCount < UInt64.bitWidth ? Scale.wide(Number.self) : .custom
            var total = Number.zero
            var lowest = Int.max
            var highest = Int.min
            for value in values where value != 0 {
                guard value.isFinite else { return fallback }
                total += abs(value)
                highest = max(highest, Int(value.exponent))
                lowest = min(lowest, Int(value.exponent) - value.significandWidth)
            }

            // A simple path costs at most the sum of absolute prices. Allow
            // room for the distance and both endpoint potential adjustments.
            let bound = total * 8
            if bound.isFinite && Int(bound.ulp.exponent) <= lowest { return .native }

            // Measure every price in units of the smallest input bit. Each price
            // must fit in one signed word. Path sums have an extra word for carries.
            guard highest - lowest < Int64.bitWidth - 1 else { return fallback }
            let units = values.map { value -> Int64 in
                guard value != 0 else { return 0 }
                let width = value.significandWidth
                let digits = Number(sign: value.sign, exponent: Number.Exponent(width), significand: value.significand)
                return Int64(digits) << (Int(value.exponent) - width - lowest)
            }
            return .units(units)
        }

        @inlinable
        mutating func cheapestAugmentingPath<Vertex, Edge>(
            in network: ResidualNetwork<Vertex, Edge, Value>
        ) -> (arcs: [Int], bottleneck: Value)? {
            let costs = self.costs
            switch scale {
                case .native, .custom:
                    return network.cheapestAugmentingPath(
                        distances: &distances,
                        parents: &parents,
                        queued: &queued,
                        queue: &queue,
                        zero: .zero,
                        extending: { distance, arc in
                            // Subtract on backward arcs. The minimum integer has no representable negation.
                            let cost = RelaxationDistance(costs[arc / 2])
                            return arc.isMultiple(of: 2) ? distance + cost : distance - cost
                        },
                        cheaper: { $0 < $1 },
                        reuseDistances: canUsePotentials
                    )
                case .units(let units):
                    return network.cheapestAugmentingPath(
                        distances: &scaled,
                        parents: &parents,
                        queued: &queued,
                        queue: &queue,
                        zero: .zero,
                        extending: { distance, arc in
                            let cost = RelaxationDistance(units[arc / 2])
                            return arc.isMultiple(of: 2) ? distance + cost : distance - cost
                        },
                        cheaper: { $0 < $1 }
                    )
                case .wide(let type):
                    return network.cheapestAugmentingPath(
                        distances: &prices,
                        parents: &parents,
                        queued: &queued,
                        queue: &queue,
                        zero: FlowCost<Value>(),
                        extending: { price, arc in
                            let rate = costs[arc / 2]
                            var next = price
                            next.extend(by: arc.isMultiple(of: 2) ? rate : -rate, as: type)
                            return next
                        },
                        cheaper: { $0.isCheaper(than: $1, as: type) }
                    )
            }
        }
    }

    extension FlowCost {
        @inlinable
        mutating func extend(by rate: Value, as type: any BinaryFloatingPoint.Type) {
            if products.isEmpty {
                // Prices are already in the input format. Away from the ends of
                // its range, TwoSum retains the entire price without a product.
                let bound = (subtotal.high + subtotal.high) + (rate + rate)
                if bound - bound == .zero {
                    subtotal.addFloatingPoint(rate)
                    return
                }
            }
            addCharge(rate, times: 1, as: type)
        }
    }

    extension ResidualNetwork {
        @inlinable
        func cheapestAugmentingPath<Distance>(
            distances: inout [Distance?],
            parents: inout [Int],
            queued: inout [Bool],
            queue: inout Deque<Int>,
            zero: Distance,
            extending: (Distance, Int) -> Distance,
            cheaper: (Distance, Distance) -> Bool,
            reuseDistances: Bool = false
        ) -> (arcs: [Int], bottleneck: Flow)? {
            if distances.isEmpty {
                distances = Array(repeating: nil, count: vertices.count)
                parents = Array(repeating: -1, count: vertices.count)
                queued = Array(repeating: false, count: vertices.count)
            } else {
                // A completed search drains the queue and clears every queued flag.
                // Only vertices reached again can contribute a parent to the next path.
                for vertex in distances.indices { distances[vertex] = nil }
            }
            queue.append(source)
            distances[source] = zero
            queued[source] = true

            while let vertex = queue.popFirst() {
                guard !cancellation.hasRunOut else { return nil }
                queued[vertex] = false
                // Only the first search for Dijkstra potentials needs prices
                // beyond the sink. A simple augmenting path ends here.
                if vertex == sink && !reuseDistances { continue }
                let distance = distances[vertex]!
                for position in offsets[vertex] ..< offsets[vertex + 1] {
                    let arc = arcs[position]
                    guard !cancellation.hasRunOut else { return nil }
                    guard capacity[arc] > .zero else { continue }
                    let next = destination[arc]
                    let candidate = extending(distance, arc)
                    if let previous = distances[next] {
                        guard cheaper(candidate, previous) else { continue }
                        if !reuseDistances, path(to: vertex, visits: next, parents: parents) { continue }
                    }
                    distances[next] = candidate
                    parents[next] = arc
                    if !queued[next] {
                        queued[next] = true
                        queue.append(next)
                    }
                }
            }

            guard distances[sink] != nil else { return nil }
            return augmentingPath(parents: parents)
        }
    }
#endif
