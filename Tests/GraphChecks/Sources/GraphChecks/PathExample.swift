/// A fixed query run by all three discovery tools before exploring new inputs.
public struct PathExample: Sendable {
    /// Stable name for selecting a replay.
    public let name: String
    /// Input in original edge order.
    public let graph: GraphSpec
    /// Query origin.
    public let source: Int
    /// Query destination.
    public let target: Int

    /// Keep these cases small, nonnegative and independent of a generator's random stream.
    public static let regressions = [
        PathExample(
            name: "An isolated vertex has a zero-edge path to itself",
            graph: GraphSpec(vertexCount: 1, arcs: []),
            source: 0,
            target: 0
        ),
        PathExample(
            name: "The cheaper parallel edge reaches the goal",
            graph: GraphSpec(
                vertexCount: 4,
                arcs: [
                    Arc(source: 0, target: 1, weight: 9),
                    Arc(source: 0, target: 1, weight: 1),
                    Arc(source: 1, target: 2, weight: 1),
                ]
            ),
            source: 0,
            target: 2
        ),
        PathExample(
            name: "A zero-cost edge retains both endpoints",
            graph: GraphSpec(vertexCount: 2, arcs: [Arc(source: 1, target: 0, weight: 0)]),
            source: 1,
            target: 0
        ),
        PathExample(
            name: "An isolated destination has no route",
            graph: GraphSpec(vertexCount: 3, arcs: [Arc(source: 0, target: 1, weight: 1)]),
            source: 0,
            target: 2
        ),
    ]
}
