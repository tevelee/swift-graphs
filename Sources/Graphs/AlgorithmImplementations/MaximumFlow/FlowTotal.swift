#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Shipments can be smaller than the gap between adjacent floating-point totals.
    /// Keep the discarded bits until reporting a total or limiting the next shipment.
    @usableFromInline
    struct FlowTotal<Flow: AdditiveArithmetic & Comparable> {
        @usableFromInline var high: Flow
        @usableFromInline var low: [Flow] = []

        @inlinable init(_ value: Flow = .zero) { high = value }

        // TwoSum recovers the rounding error even when the larger input comes last.
        @inlinable
        static func error(_ a: Flow, _ b: Flow, sum: Flow) -> Flow {
            let used = sum - a
            return (a - (sum - used)) + (b - used)
        }

        @inlinable
        static func += (total: inout Self, amount: Flow) {
            if Flow.self is any BinaryFloatingPoint.Type {
                total.addFloatingPoint(amount)
            } else {
                total.high += amount
            }
        }

        @inlinable
        mutating func addFloatingPoint(_ amount: Flow) {
            // Merge from smallest to largest. Nonzero errors occupy disjoint bits.
            var carry = amount
            var count = 0
            for index in low.indices {
                let part = low[index]
                let sum = carry + part
                let lost = Self.error(carry, part, sum: sum)
                if lost != .zero {
                    low[count] = lost
                    count += 1
                }
                carry = sum
            }
            let sum = high + carry
            if sum - sum == .zero {
                let lost = Self.error(high, carry, sum: sum)
                low.removeLast(low.count - count)
                if lost != .zero { low.append(lost) }
            } else {
                low.removeAll()
            }
            high = sum
        }

        // Round down to cap an augmentation. A later one can carry the last fraction.
        @inlinable
        func rounded(down: Bool = false) -> Flow {
            var value = high
            for index in low.indices.reversed() {
                let part = low[index]
                let sum = value + part
                let lost = Self.error(value, part, sum: sum)
                if lost != .zero {
                    if down {
                        if lost < .zero, let value = sum as? any BinaryFloatingPoint, let lower = value.nextDown as? Flow {
                            return lower
                        }
                        return sum
                    }
                    // A smaller part of the same sign breaks an exact halfway tie.
                    if index > 0, (low[index - 1] > .zero) == (lost > .zero) {
                        let step = lost + lost
                        if (sum + step) - sum == step { return sum + step }
                    }
                    return sum
                }
                value = sum
            }
            return value
        }
    }
#endif
