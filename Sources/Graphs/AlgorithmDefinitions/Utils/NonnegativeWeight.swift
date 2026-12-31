/// An edge weight that is never negative.
///
/// Dijkstra's algorithm and the strategies built on it settle a vertex once, when no cheaper route to it can remain. A negative
/// weight breaks that rule and leads to wrong routes, so these strategies accept only types that conform to this protocol.
///
/// Unsigned integers conform, including `UInt128` on platforms that support it.
/// For signed types such as `Int` and `Double`, use ``CostDefinition/nonnegative(_:)``
/// only when every cost is nonnegative. It checks each cost as the algorithm reads it.
///
/// If costs can be negative, choose a query that supports them. For example, on a graph with vertex and edge lists,
/// Bellman–Ford can find a route from one source. It cannot serve as the strategy for `fromAnyOf(sources).search(using:)`.
///
/// ```swift
/// graph.shortestPath(from: home, to: office, using: .dijkstra(weight: .nonnegative(.property(\.minutes))))
/// graph.shortestPath(from: home, to: office, using: .bellmanFord(weight: .property(\.minutes)))
/// ```
///
/// On a graph that stores one numeric value per edge, such as a `WeightedGraph`, a strategy called without `weight:` reads that
/// value directly. Store an unsigned number or validate signed values with Nonnegative(exactly:) before insertion.
///
/// A numeric type of your own can conform without further code. Conform it only if it cannot represent a value below `.zero`,
/// because the strategies do not check again.
public protocol NonnegativeWeight {
    /// The type in which weights add up to the distance of a route.
    associatedtype Distance: AdditiveArithmetic & Comparable = Self

    /// The distance that an edge with this weight adds to a route.
    var distance: Distance { get }
}

extension NonnegativeWeight where Distance == Self {
    /// The weight itself.
    @inlinable
    public var distance: Self { self }
}

extension UInt: NonnegativeWeight {}
extension UInt8: NonnegativeWeight {}
extension UInt16: NonnegativeWeight {}
extension UInt32: NonnegativeWeight {}
extension UInt64: NonnegativeWeight {}
#if compiler(>=6.0)
    @available(macOS 15, iOS 18, watchOS 11, tvOS 18, visionOS 2, *)
    extension UInt128: NonnegativeWeight {}
#endif

// Signed numbers do not conform. Declaring that explains how to continue at every call that needs a nonnegative weight,
// where the compiler would otherwise only report the missing conformance.
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Int: NonnegativeWeight {}
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Int8: NonnegativeWeight {}
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Int16: NonnegativeWeight {}
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Int32: NonnegativeWeight {}
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Int64: NonnegativeWeight {}
#if compiler(>=6.0)
    @available(macOS 15, iOS 18, watchOS 11, tvOS 18, visionOS 2, *)
    @available(
        *,
        unavailable,
        message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
    )
    extension Int128: NonnegativeWeight {}
#endif
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Float: NonnegativeWeight {}
@available(
    *,
    unavailable,
    message: "Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights."
)
extension Double: NonnegativeWeight {}

/// A value that was checked to be zero or more.
///
/// Use it to pass signed weights to strategies that require a ``NonnegativeWeight``. Distances come back in the type of the value.
/// A property can also store it. Every value is then checked when it is written, whether or not a search reads it later:
///
/// ```swift
/// enum Toll: EdgeProperty { static let defaultValue = Nonnegative(0.0) }
/// ```
public struct Nonnegative<Value: AdditiveArithmetic & Comparable>: NonnegativeWeight {
    /// The checked value.
    public let value: Value

    /// Checks a value.
    ///
    /// - Precondition: `value` is zero or more. This excludes a floating-point value that is not a number.
    @inlinable
    public init(_ value: Value) {
        precondition(value >= .zero, "Expected a nonnegative value, got \(value).")
        self.value = value
    }

    /// Returns nil for negative or unordered values, including NaN.
    @inlinable
    public init?(exactly value: Value) {
        guard value >= .zero else { return nil }
        self.value = value
    }

    @inlinable
    public var distance: Value { value }
}

extension Nonnegative: Equatable {}
extension Nonnegative: Hashable where Value: Hashable {}
extension Nonnegative: Sendable where Value: Sendable {}
