/// A protocol for defining property types that can be associated with graph elements.
///
/// Conforming types must provide a default value that is used when a property has not been explicitly set.
/// Use ``VertexProperty`` for vertex properties and ``EdgeProperty`` for edge properties.
public protocol GraphProperty<Value> {
    // On 6.2+ the heterogeneous bag uses this requirement to store values as any Sendable.
    // Generic traversal keys can still admit non-Sendable specializations on these compilers.
    // Earlier toolchains use Any storage to support actor-local edge and weight types.
    #if compiler(>=6.2)
        /// The type of the property. It has to be `Sendable` with Swift 6.2 and later.
        associatedtype Value: Sendable
    #else
        /// The type of the property.
        associatedtype Value
    #endif

    /// The default value for this property.
    static var defaultValue: Value { get }
}

/// A protocol for property types that can be associated with graph vertices.
public protocol VertexProperty<Value>: GraphProperty {}

/// A protocol for property types that can be associated with graph edges.
public protocol EdgeProperty<Value>: GraphProperty {}

extension Optional: GraphProperty where Wrapped: GraphProperty {
    @inlinable
    public static var defaultValue: Self { nil }
}
extension Optional: VertexProperty where Wrapped: VertexProperty {}
extension Optional: EdgeProperty where Wrapped: EdgeProperty {}
