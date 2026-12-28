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
