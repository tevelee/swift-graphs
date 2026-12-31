#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension Hungarian {
        // Every finite binary cost is an integer multiple of the smallest bit in
        // the input. The assignment only compares sums, so it needs no conversion back.
        @inlinable
        func matching<Number: BinaryFloatingPoint>(
            _ costs: AssignmentCosts<Graph, Cost>,
            as _: Number.Type,
            partitions: MatchingPartitions<Vertex>,
            observation: AlgorithmObservation<Event>?
        ) -> MatchingResult<Vertex, Edge>? {
            guard Number.significandBitCount < UInt64.bitWidth,
                let amounts = costs.amounts as? [Amount<Number>]
            else { return nil }

            var lowest = Int.max
            var highest = Int.min
            for amount in amounts where amount.magnitude != 0 {
                let value = amount.magnitude
                guard value.isFinite else { return nil }
                highest = max(highest, Int(value.exponent))
                lowest = min(lowest, Int(value.exponent) - value.significandWidth)
            }
            guard lowest <= highest else { return nil }

            // A gap between groups of digits can be much wider than the scores need.
            // Comparing two matchings subtracts at most 2 * left.count signed costs.
            // Leave enough bits for all lower terms together to stay below one upper unit.
            var shifts: [Int] = []
            if highest - lowest >= UInt64.bitWidth {
                shifts = Array(repeating: 0, count: highest - lowest + 1)
                for amount in amounts where amount.magnitude != 0 {
                    let width = amount.magnitude.significandWidth
                    let start = Int(amount.magnitude.exponent) - width - lowest
                    shifts[start] = max(shifts[start], width + 1)
                }
                let padding = Int.bitWidth - costs.left.count.leadingZeroBitCount + 1
                var end = 0
                var omitted = 0
                for bit in shifts.indices {
                    if shifts[bit] > 0 {
                        omitted += max(0, bit - end - padding)
                        end = max(end, bit + shifts[bit])
                    }
                    shifts[bit] = bit - omitted
                }
                highest -= omitted
            }

            func parts(_ value: Number) -> (digits: UInt64, shift: Int) {
                guard value != 0 else { return (0, 0) }
                let width = value.significandWidth
                let digits = Number(sign: .plus, exponent: Number.Exponent(width), significand: value.significand)
                let start = Int(value.exponent) - width - lowest
                return (UInt64(digits), shifts.isEmpty ? start : shifts[start])
            }

            if highest - lowest < UInt64.bitWidth {
                let words = amounts.map { amount in
                    let (digits, shift) = parts(amount.magnitude)
                    return Amount(digits << shift, negative: amount.negative)
                }
                // The same bound used by AssignmentCosts.words, including the potential updates.
                if (UInt64.max >> (highest - lowest + 1)) / 16 >= UInt64(costs.left.count) {
                    return matching(of: AssignmentSearch(costs, amounts: words), partitions: partitions, observation: observation)
                }
                let sums = words.lazy.map { Amount(RelaxationDistance($0.magnitude), negative: $0.negative) }
                return matching(of: AssignmentSearch(costs, amounts: sums), partitions: partitions, observation: observation)
            }

            let sums = amounts.lazy.map { amount in
                let (digits, shift) = parts(amount.magnitude)
                return Amount(AssignmentMagnitude(digits, shiftedBy: shift), negative: amount.negative)
            }
            return matching(of: AssignmentSearch(costs, amounts: sums), partitions: partitions, observation: observation)
        }
    }

    /// Nonnegative multiples of a common binary unit when the edge costs span more than one word.
    /// Amount handles signs and always subtracts the smaller magnitude from the larger one.
    @usableFromInline
    struct AssignmentMagnitude: Comparable, AdditiveArithmetic, Sendable {
        private var words: [UInt64] = []

        @usableFromInline
        init(_ digits: UInt64, shiftedBy shift: Int) {
            guard digits != 0 else { return }
            words = Array(repeating: 0, count: shift / UInt64.bitWidth)
            let offset = shift % UInt64.bitWidth
            words.append(digits << offset)
            let high = digits >> (UInt64.bitWidth - offset)
            if high != 0 { words.append(high) }
        }

        @usableFromInline static let zero = Self(0, shiftedBy: 0)

        @usableFromInline
        static func < (lhs: Self, rhs: Self) -> Bool {
            if lhs.words.count != rhs.words.count { return lhs.words.count < rhs.words.count }
            for i in lhs.words.indices.reversed() where lhs.words[i] != rhs.words[i] {
                return lhs.words[i] < rhs.words[i]
            }
            return false
        }

        @usableFromInline
        static func + (lhs: Self, rhs: Self) -> Self {
            lhs.combining(rhs, subtracting: false)
        }

        @usableFromInline
        static func - (lhs: Self, rhs: Self) -> Self {
            lhs.combining(rhs, subtracting: true)
        }

        private func combining(_ other: Self, subtracting: Bool) -> Self {
            if other.words.isEmpty { return self }
            if words.isEmpty { return other }
            if subtracting && self == other { return .zero }
            var result = Self.zero
            let count = max(words.count, other.words.count)
            result.words.reserveCapacity(count + 1)
            var carry: UInt64 = 0
            for i in 0 ..< count {
                let a = i < words.count ? words[i] : 0
                let b = i < other.words.count ? other.words[i] : 0
                let (first, overflow) = subtracting ? a.subtractingReportingOverflow(b) : a.addingReportingOverflow(b)
                let (word, extra) = subtracting ? first.subtractingReportingOverflow(carry) : first.addingReportingOverflow(carry)
                result.words.append(word)
                carry = overflow || extra ? 1 : 0
            }
            assert(!subtracting || carry == 0)
            if carry != 0 { result.words.append(carry) }
            while result.words.last == 0 { result.words.removeLast() }
            return result
        }
    }
#endif
