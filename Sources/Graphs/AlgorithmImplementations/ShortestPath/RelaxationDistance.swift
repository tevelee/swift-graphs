// Bellman-Ford can traverse a negative cycle many times before the final
// cycle check. Keep the signed number of integer wraps alongside the low
// word, so the order of those distances remains exact across a wrap.
@usableFromInline
struct RelaxationDistance<Weight: AdditiveArithmetic & Comparable>: Comparable, AdditiveArithmetic {
    @usableFromInline let wraps: Int
    @usableFromInline let value: Weight

    @inlinable
    init(_ value: Weight, wraps: Int = 0) {
        self.value = value
        self.wraps = wraps
    }

    @inlinable
    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.wraps == rhs.wraps ? lhs.value < rhs.value : lhs.wraps < rhs.wraps
    }

    @inlinable static var zero: Self { Self(.zero) }

    @inlinable
    static func + (lhs: Self, rhs: Self) -> Self {
        lhs.combining(rhs, subtracting: false)
    }

    @inlinable
    static func - (lhs: Self, rhs: Self) -> Self {
        lhs.combining(rhs, subtracting: true)
    }

    @inlinable
    func combining(_ other: Self, subtracting: Bool) -> Self {
        let high = subtracting ? wraps - other.wraps : wraps + other.wraps
        func combine<Integer: FixedWidthInteger>(_ lhs: Integer) -> Self {
            guard let rhs = other.value as? Integer else { preconditionFailure("Distance types must match") }
            let (low, overflow) = subtracting ? lhs.subtractingReportingOverflow(rhs) : lhs.addingReportingOverflow(rhs)
            guard let result = low as? Weight else { preconditionFailure("Sum and distance types must match") }
            // Subtracting a positive value borrows one word. Subtracting a negative one carries.
            guard overflow else { return Self(result, wraps: high) }
            let carry = rhs < 0 ? -1 : 1
            return Self(result, wraps: subtracting ? high - carry : high + carry)
        }
        // Most integer costs are `Int`. Skip the box that a protocol cast needs.
        if let lhs = value as? Int, let rhs = other.value as? Int {
            let (low, overflow) = subtracting ? lhs.subtractingReportingOverflow(rhs) : lhs.addingReportingOverflow(rhs)
            if !overflow, let result = low as? Weight { return Self(result, wraps: high) }
        }
        // A failed protocol cast still costs a runtime lookup per relaxation.
        // Let specialization eliminate it for common floating-point distances.
        if Weight.self != Double.self, Weight.self != Float.self, let integer = value as? any FixedWidthInteger {
            return combine(integer)
        }
        return Self(subtracting ? value - other.value : value + other.value)
    }

    @inlinable
    var cost: Cost<Weight> {
        wraps == 0 ? .finite(value) : .infinite
    }
}
