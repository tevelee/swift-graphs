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
    }
#endif
