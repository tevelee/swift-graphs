#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Retain the low bits of a sum of floating-point weights or products.
    /// A wide accumulator preserves finite terms even across overflow and underflow.
    @usableFromInline
    struct BinarySum<Value: AdditiveArithmetic & Comparable> {
        @usableFromInline var subtotal = CompensatedSum<Value>()
        @usableFromInline var products = BinaryProductSum()

        @inlinable init() {}

        @inlinable
        mutating func add(_ rate: Value, as type: any BinaryFloatingPoint.Type) {
            if products.isEmpty {
                // Weights are already in the input format. Away from the ends of
                // its range, TwoSum retains the entire weight without a product.
                let bound = (subtotal.high + subtotal.high) + (rate + rate)
                if bound - bound == .zero {
                    subtotal.addFloatingPoint(rate)
                    return
                }
            }
            addWide(rate, as: type)
        }

        @inlinable
        mutating func addWide<Number: BinaryFloatingPoint>(_ weight: Value, as _: Number.Type) {
            guard let value = weight as? Number, let previous = subtotal.high as? Number else {
                preconditionFailure("Sum and weight types must match")
            }
            guard Number.significandBitCount < UInt64.bitWidth, value.isFinite else {
                products = BinaryProductSum()
                subtotal.addFloatingPoint(weight)
                return
            }
            guard previous.isFinite else { return }
            if products.isEmpty { products = expanded(as: Number.self) }
            products.add(value, times: 1)
        }

        @inlinable
        mutating func addProduct<Number: BinaryFloatingPoint>(_ price: Value, times amount: Value, as _: Number.Type) where Value: SignedNumeric {
            guard let rate = price as? Number, let units = amount as? Number, let previous = subtotal.high as? Number else {
                preconditionFailure("Sum and factor types must match")
            }
            guard Number.significandBitCount < UInt64.bitWidth, rate.isFinite, units.isFinite else {
                products = BinaryProductSum()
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
        func isLess(than other: Self, as type: any BinaryFloatingPoint.Type) -> Bool where Value: SignedNumeric {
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
        func expanded<Number: BinaryFloatingPoint>(as _: Number.Type) -> BinaryProductSum {
            guard products.isEmpty, let leading = subtotal.high as? Number else { return products }
            var sum = BinaryProductSum()
            sum.add(leading, times: 1)
            for case let part as Number in subtotal.low { sum.add(part, times: 1) }
            return sum
        }

        @inlinable
        func rounded() -> Value {
            if products.isEmpty { return subtotal.rounded() }
            guard let type = Value.self as? any BinaryFloatingPoint.Type,
                let value = products.rounded(as: type) as? Value
            else { preconditionFailure("Only floating-point sums have a wide accumulator") }
            return value
        }
    }
#endif
