/// Vertices of which no two share an edge.
public struct IndependentSet<Vertex, Value> {
    /// The chosen vertices, in graph order.
    public let vertices: [Vertex]
    /// All other vertices, in graph order. Every edge touches at least one of them.
    ///
    /// If the set is optimal, this is also the cheapest such selection, where the value of a vertex is its cost. For example, these are
    /// the crossings that need a camera so that every street is watched.
    public let vertexCover: [Vertex]
    /// The sum of the values of the chosen vertices. Without values it is their number.
    public let value: Value
    /// Whether no other set has a higher value. It is false where a proof would take too long.
    public let isOptimal: Bool

    /// Creates a set from its parts.
    @inlinable
    public init(vertices: [Vertex], vertexCover: [Vertex], value: Value, isOptimal: Bool) {
        self.vertices = vertices
        self.vertexCover = vertexCover
        self.value = value
        self.isOptimal = isOptimal
    }
}

extension IndependentSet: Sendable where Vertex: Sendable, Value: Sendable {}
extension IndependentSet: Equatable where Vertex: Equatable, Value: Equatable {}
extension IndependentSet: Hashable where Vertex: Hashable, Value: Hashable {}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds as many vertices as possible of which no two share an edge.
        ///
        /// Let each edge stand for a conflict, such as two bookings that overlap or two radio masts that disturb each other. The result is
        /// the largest selection without conflicts.
        ///
        /// The direction of the edges does not matter. A vertex with a loop is in conflict with itself and never chosen.
        ///
        /// - Returns: The largest set, or a large one if a proof would take too long. Check ``IndependentSet/isOptimal`` to tell them
        ///   apart. The same graph always gives the same set.
        @inlinable
        public func maximumIndependentSet() -> IndependentSet<VertexDescriptor, Int> { maximumIndependentSet { _ in 1 } }

        /// Finds the most valuable vertices of which no two share an edge.
        ///
        /// Let each edge stand for a conflict, such as two bookings that overlap. The result is the selection without conflicts that is
        /// worth the most.
        ///
        /// ```swift
        /// let accepted = conflicts.maximumIndependentSet(value: \.price)
        /// ```
        ///
        /// The direction of the edges does not matter. A vertex with a loop is in conflict with itself and never chosen.
        ///
        /// - Parameter value: Returns what a vertex is worth. Vertices without a positive value are left out.
        /// - Returns: The most valuable set, or a good one if a proof would take too long. Check ``IndependentSet/isOptimal`` to tell
        ///   them apart. The same graph and values always give the same set.
        /// - Throws: Any error thrown by `value`.
        @inlinable
        public func maximumIndependentSet<Value: AdditiveArithmetic & Comparable>(
            value: (VertexDescriptor) throws -> Value
        ) rethrows -> IndependentSet<VertexDescriptor, Value> {
            let cancellation = GraphCancellation(Self.self)
            let neighbors = SimpleNeighbors(self)
            let values = try neighbors.vertices.map(value)
            var solver = IndependentSetSolver(rows: neighbors.rows, values: values, isExcluded: neighbors.hasLoop)
            solver.solve(cancellation)
            let chosen = values.indices.filter { solver.isChosen[$0] }
            return IndependentSet(
                vertices: chosen.map { neighbors.vertices[$0] },
                vertexCover: values.indices.filter { !solver.isChosen[$0] }.map { neighbors.vertices[$0] },
                value: chosen.reduce(.zero) { $0 + values[$1] },
                isOptimal: solver.isOptimal
            )
        }
    }
#endif
