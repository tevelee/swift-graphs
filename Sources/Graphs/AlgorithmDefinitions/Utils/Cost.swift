/// Represents a cost that can be either finite or infinite.
public enum Cost<Weight> {
    /// No route is known.
    case infinite
    /// The total weight of a route.
    case finite(Weight)
}

extension Cost {
    /// The total weight of the route, or nil if no route is known.
    @inlinable
    public var finiteValue: Weight? {
        guard case .finite(let weight) = self else { return nil }
        return weight
    }
}

extension Cost: Equatable where Weight: Equatable {}

extension Cost: Comparable where Weight: Comparable {
    @inlinable
    public static func < (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case (.infinite, _): false
            case (_, .infinite): true
            case (.finite(let lhsValue), .finite(let rhsValue)): lhsValue < rhsValue
        }
    }
}

extension Cost where Weight: AdditiveArithmetic {
    /// Adds two costs. The sum is infinite if either of them is.
    @inlinable
    public static func + (lhs: Self, rhs: Self) -> Self {
        switch (lhs, rhs) {
            case (.infinite, _), (_, .infinite):
                return .infinite
            case (.finite(let lhsValue), .finite(let rhsValue)):
                return .finite(lhsValue + rhsValue)
        }
    }

    /// Adds a weight to a cost. An infinite cost stays infinite.
    // Disfavored so that `weights.reduce(0, +)` adds weights: a literal can also be a cost.
    @_disfavoredOverload
    @inlinable
    public static func + (lhs: Self, rhs: Weight) -> Self {
        switch lhs {
            case .infinite:
                return .infinite
            case .finite(let lhsValue):
                return .finite(lhsValue + rhs)
        }
    }
}

extension Cost: ExpressibleByIntegerLiteral where Weight: ExpressibleByIntegerLiteral {
    @inlinable
    public init(integerLiteral value: Weight.IntegerLiteralType) {
        self = .finite(Weight(integerLiteral: value))
    }
}

extension Cost: ExpressibleByFloatLiteral where Weight: ExpressibleByFloatLiteral {
    @inlinable
    public init(floatLiteral value: Weight.FloatLiteralType) {
        self = .finite(Weight(floatLiteral: value))
    }
}

extension Cost: ExpressibleByNilLiteral {
    @inlinable
    public init(nilLiteral: ()) {
        self = .infinite
    }
}

extension Cost: Sendable where Weight: Sendable {}
