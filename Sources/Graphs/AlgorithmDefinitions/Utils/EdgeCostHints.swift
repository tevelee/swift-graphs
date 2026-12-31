// An inline edge is its own descriptor. Give key paths a root so the
// diagnostic can direct callers to the reader that accepts that field.
extension CostDefinition {
    @_disfavoredOverload
    @available(
        *,
        unavailable,
        message: "'.value(…)' reads the stored value of an EdgeValuedGraph. Use '.edge(…)' for a field on the edge descriptor."
    )
    public static func value(_ extract: @escaping (Graph.EdgeDescriptor) -> Cost) -> Self {
        fatalError("unavailable")
    }
}

// An explicit result type can determine Cost. Without one, Swift needs a concrete
// cost to diagnose the reader. UInt also satisfies the default distance constraints.
extension CostDefinition {
    @_disfavoredOverload
    @available(
        *,
        unavailable,
        message: """
            '.value' uses the whole edge value of an EdgeValuedGraph as the cost. \
            Use '.value(…)' to convert it, '.edge(…)' for a descriptor or '.property(…)' for a named property.
            """
    )
    public static var value: Self { fatalError("unavailable") }
}

extension CostDefinition where Cost == UInt {
    @_disfavoredOverload
    @available(
        *,
        unavailable,
        message: """
            '.value' uses the whole edge value of an EdgeValuedGraph as the cost. \
            Use '.value(…)' to convert it, '.edge(…)' for a descriptor or '.property(…)' for a named property.
            """
    )
    public static var value: Self { fatalError("unavailable") }
}

// Keep both spellings diagnostic-only. The concrete property container gives
// Swift a root for key paths when the graph has no EdgeProperties type.
extension CostDefinition {
    @_disfavoredOverload
    @available(
        *,
        unavailable,
        message: "'.property' requires an EdgePropertyGraph. Use '.value' for a stored edge value or '.edge(…)' for an edge descriptor."
    )
    public static func property<P: EdgeProperty>(_ key: P.Type) -> Self where Cost == P.Value {
        fatalError("unavailable")
    }

    @_disfavoredOverload
    @available(
        *,
        unavailable,
        message: """
            '.property' requires an EdgePropertyGraph. The closure or key path must read its EdgeProperties type. \
            Use '.value(…)' for a stored value or '.edge(…)' for a descriptor.
            """
    )
    public static func property(_ extract: @escaping (EdgePropertyValues) -> Cost) -> Self {
        fatalError("unavailable")
    }
}
