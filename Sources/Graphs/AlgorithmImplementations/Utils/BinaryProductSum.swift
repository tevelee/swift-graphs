#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// An exact sum of finite binary products. The unit is the square of the
    /// smallest positive value, so even products below the subnormal range fit.
    @usableFromInline
    struct BinaryProductSum {
        // Each signed digit has magnitude below 2^32. Int64 leaves room for a
        // second digit and a carry, even when both terms have the same sign.
        private var digits: [Int64] = []

        @usableFromInline init() {}

        @usableFromInline var isEmpty: Bool { digits.isEmpty }

        @usableFromInline
        mutating func add<Number: BinaryFloatingPoint>(_ price: Number, times amount: Number) {
            guard price != 0, amount != 0 else { return }
            func parts(_ value: Number) -> (bits: UInt64, shift: Int) {
                let width = value.significandWidth
                let bits = Number(sign: .plus, exponent: Number.Exponent(width), significand: value.significand)
                return (UInt64(bits), Int(value.exponent) - width - Int(Number.leastNonzeroMagnitude.exponent))
            }
            let a = parts(price)
            let b = parts(amount)
            let product = a.bits.multipliedFullWidth(by: b.bits)
            let shift = a.shift + b.shift
            let negative = price.sign != amount.sign
            add(product.low, at: shift, negative: negative)
            add(product.high, at: shift + 64, negative: negative)
        }

        private mutating func add(_ word: UInt64, at bit: Int, negative: Bool) {
            guard word != 0 else { return }
            var index = bit / 32
            let offset = bit % 32
            let radix: Int64 = 1 << 32
            var carry: Int64 = 0
            // An unaligned word spans at most three digits.
            var part = word << offset
            var remaining = word >> (32 - offset)
            if digits.count < index { digits.append(contentsOf: repeatElement(0, count: index - digits.count)) }
            repeat {
                let digit = Int64(UInt32(truncatingIfNeeded: part))
                carry += negative ? -digit : digit
                part = remaining
                remaining >>= 32
                if index == digits.count { digits.append(0) }
                carry += digits[index]
                digits[index] = carry % radix
                carry /= radix
                index += 1
            } while part != 0 || carry != 0
        }

        // A signed digit can borrow from a higher one. Propagate the
        // difference in base 2^32 to read its sign without rounding either sum.
        @usableFromInline
        func isLess(than other: Self) -> Bool {
            var carry: Int64 = 0
            for index in 0 ..< max(digits.count, other.digits.count) {
                if index < digits.count { carry += digits[index] }
                if index < other.digits.count { carry -= other.digits[index] }
                carry >>= 32
            }
            return carry < 0
        }

        @usableFromInline
        func rounded<Number: BinaryFloatingPoint>(as _: Number.Type) -> Number {
            // The leading nonzero digit determines the sign. Borrow from higher
            // digits to read the magnitude without changing the running sum.
            guard let last = digits.lastIndex(where: { $0 != 0 }) else { return 0 }
            let negative = digits[last] < 0
            var borrow: Int64 = 0
            let magnitude = digits[...last].map { digit in
                let value = (negative ? -digit : digit) + borrow
                borrow = value >> 32
                return UInt32(truncatingIfNeeded: value)
            }
            guard let top = magnitude.lastIndex(where: { $0 != 0 }), let bottom = magnitude.firstIndex(where: { $0 != 0 }) else { return 0 }
            let highest = top * 32 + 31 - magnitude[top].leadingZeroBitCount
            let lowest = bottom * 32 + magnitude[bottom].trailingZeroBitCount
            func bit(_ position: Int) -> UInt64 {
                UInt64((magnitude[position / 32] >> (position % 32)) & 1)
            }

            // Keep a full significand or stop at the smallest subnormal.
            // At exactly half a step, round to the even significand.
            let minimum = Int(Number.leastNonzeroMagnitude.exponent)
            let cut = max(highest - Number.significandBitCount, -minimum)
            var retained: UInt64 = 0
            for index in stride(from: highest, through: cut, by: -1) {
                retained = (retained << 1) | bit(index)
            }
            var result = Number(sign: .plus, exponent: Number.Exponent(cut + 2 * minimum), significand: Number(retained))
            if highest >= cut - 1, bit(cut - 1) != 0, lowest < cut - 1 || retained & 1 != 0 {
                result = result.nextUp
            }
            return negative ? -result : result
        }
    }
#endif
