#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Keep the discarded bits of floating-point additions until a caller needs the rounded total.
    @usableFromInline
    struct CompensatedSum<Value: AdditiveArithmetic & Comparable> {
        @usableFromInline var high: Value
        @usableFromInline var low: [Value] = []

        @inlinable init(_ value: Value = .zero) { high = value }

        // TwoSum recovers the rounding error even when the larger input comes last.
        @inlinable
        static func error(_ a: Value, _ b: Value, sum: Value) -> Value {
            let used = sum - a
            return (a - (sum - used)) + (b - used)
        }

        @inlinable
        static func += (total: inout Self, amount: Value) {
            if Value.self is any BinaryFloatingPoint.Type {
                total.addFloatingPoint(amount)
            } else {
                total.high += amount
            }
        }

        @inlinable
        mutating func addFloatingPoint(_ amount: Value) {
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
        func rounded(down: Bool = false) -> Value {
            var value = high
            for index in low.indices.reversed() {
                let part = low[index]
                let sum = value + part
                let lost = Self.error(value, part, sum: sum)
                if lost != .zero {
                    if down {
                        if lost < .zero, let value = sum as? any BinaryFloatingPoint, let lower = value.nextDown as? Value {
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
