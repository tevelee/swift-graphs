// Keep the signed number of integer wraps alongside the low word. Distances
// remain ordered across a wrap, and subtracting a shared path prefix can
// bring an out-of-range total back into range.
@usableFromInline
struct RelaxationDistance<Weight: AdditiveArithmetic>: AdditiveArithmetic {
    @usableFromInline let wraps: Int
    @usableFromInline let value: Weight

    @inlinable
    init(_ value: Weight, wraps: Int = 0) {
        self.value = value
        self.wraps = wraps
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
        // These comparisons have a known result once the type is specialized, and no cast is left. Looking up
        // the conformance for each sum takes much longer than the addition, even if there is none to find.
        if Weight.self == Double.self || Weight.self == Float.self {
            return Self(subtracting ? value - other.value : value + other.value)
        }
        if Weight.self == Int.self { return combining(other, subtracting: subtracting, as: Int.self) }
        if Weight.self == UInt.self { return combining(other, subtracting: subtracting, as: UInt.self) }
        if Weight.self == Int64.self { return combining(other, subtracting: subtracting, as: Int64.self) }
        if Weight.self == UInt64.self { return combining(other, subtracting: subtracting, as: UInt64.self) }
        if Weight.self == Int32.self { return combining(other, subtracting: subtracting, as: Int32.self) }
        if Weight.self == UInt32.self { return combining(other, subtracting: subtracting, as: UInt32.self) }
        if Weight.self == Int16.self { return combining(other, subtracting: subtracting, as: Int16.self) }
        if Weight.self == UInt16.self { return combining(other, subtracting: subtracting, as: UInt16.self) }
        if Weight.self == Int8.self { return combining(other, subtracting: subtracting, as: Int8.self) }
        if Weight.self == UInt8.self { return combining(other, subtracting: subtracting, as: UInt8.self) }
        if let integer = Weight.self as? any FixedWidthInteger.Type { return combining(other, subtracting: subtracting, as: integer) }
        return Self(subtracting ? value - other.value : value + other.value)
    }

    @inlinable
    func combining<Integer: FixedWidthInteger>(_ other: Self, subtracting: Bool, as _: Integer.Type) -> Self {
        guard let lhs = value as? Integer, let rhs = other.value as? Integer else { preconditionFailure("Distance types must match") }
        let high = subtracting ? wraps - other.wraps : wraps + other.wraps
        let (low, overflow) = subtracting ? lhs.subtractingReportingOverflow(rhs) : lhs.addingReportingOverflow(rhs)
        guard let result = low as? Weight else { preconditionFailure("Sum and distance types must match") }
        // Subtracting a positive value borrows one word. Subtracting a negative one carries.
        guard overflow else { return Self(result, wraps: high) }
        let carry = rhs < 0 ? -1 : 1
        return Self(result, wraps: subtracting ? high - carry : high + carry)
    }

    @inlinable
    var cost: Cost<Weight> {
        wraps == 0 ? .finite(value) : .infinite
    }
}

extension RelaxationDistance: Comparable where Weight: Comparable {
    @inlinable
    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.wraps == rhs.wraps ? lhs.value < rhs.value : lhs.wraps < rhs.wraps
    }
}
