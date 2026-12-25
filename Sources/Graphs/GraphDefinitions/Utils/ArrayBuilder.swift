/// Generic result builder for constructing arrays of any type.
@resultBuilder
public struct ArrayBuilder<Element> {
    /// Creates a result builder.
    @inlinable
    public init() {}

    /// Turns one expression into a list.
    @inlinable
    public static func buildExpression(_ expression: Element) -> [Element] {
        [expression]
    }

    /// Joins the statements of a block.
    @inlinable
    public static func buildBlock(_ components: [Element]...) -> [Element] {
        components.flatMap { $0 }
    }

    /// Joins the results of a loop.
    @inlinable
    public static func buildArray(_ components: [[Element]]) -> [Element] {
        components.flatMap { $0 }
    }

    /// Adds nothing when the condition is false.
    @inlinable
    public static func buildOptional(_ component: [Element]?) -> [Element] {
        component ?? []
    }

    /// Uses the first branch of a condition.
    @inlinable
    public static func buildEither(first component: [Element]) -> [Element] {
        component
    }

    /// Uses the second branch of a condition.
    @inlinable
    public static func buildEither(second component: [Element]) -> [Element] {
        component
    }
}
