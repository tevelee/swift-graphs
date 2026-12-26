#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // Every examined cost is a multiple of the smallest bit seen. If the
    // spacing at the largest candidate is no greater than that bit, all
    // partial sums up to that candidate are representable in either order.
    // Include losing edges too: any cheaper path must enter the settled
    // region through one of these candidates. Nonnegative prefixes cannot
    // reduce the cost of the suffix at that boundary.
    @usableFromInline
    struct ReverseSumPrecision {
        @usableFromInline init() {}
        @usableFromInline var requiresForward = false
        @usableFromInline var smallestBit = Int.max
        @usableFromInline var largestSpacing = Int.min

        // Keep both checks visible to the optimizer so concrete client searches
        // can specialize the floating-point casts in the relaxation loop.
        @inlinable
        mutating func accepts<T: BinaryFloatingPoint>(_ edge: T, total: Any) -> Bool {
            guard let sum = total as? T, sum.isFinite else { return false }
            if edge > 0 {
                smallestBit = min(smallestBit, Int(edge.exponent) - edge.significandWidth)
            }
            largestSpacing = max(largestSpacing, Int(sum.ulp.exponent))
            return largestSpacing <= smallestBit
        }

        @inlinable
        mutating func record<Weight>(_ value: Weight, total: Cost<Weight>) {
            guard !requiresForward else { return }
            guard case .finite(let sum) = total, let edge = value as? any BinaryFloatingPoint,
                accepts(edge, total: sum)
            else {
                requiresForward = true
                return
            }
        }

        // Suppose that adding from both ends gives one route the total `best`. A route that costs no more in
        // travel order then has at most the returned total when added from both ends.
        //
        // Each sum of nonnegative costs is off by at most half an `ulpOfOne` per addition. Four such sums
        // separate the two totals, and the limit allows for almost twice their error. `additions` is at least
        // the number of edges that either route has among the vertices reached so far.
        @inlinable
        static func limit<Weight>(for best: Weight, additions: Int) -> Weight? {
            func widened<T: FloatingPoint>(_ best: T) -> T? {
                let slack = 4 * T(additions) * T.ulpOfOne
                return slack < 1 / 8 ? best + best * slack : nil
            }
            guard let best = best as? any FloatingPoint else { return nil }
            return widened(best) as? Weight
        }

        // The least that the same costs can add up to in another order. `nil` if rounding makes the total useless.
        // Totals of other types are exact.
        @inlinable
        static func lowerBound<Weight>(for total: Weight, additions: Int) -> Weight? {
            func lowered<T: FloatingPoint>(_ total: T) -> T? {
                let slack = 4 * T(additions) * T.ulpOfOne
                return slack < 1 / 8 ? total - total * slack : nil
            }
            guard let total = total as? any FloatingPoint else { return total }
            return lowered(total) as? Weight
        }
    }
#endif
