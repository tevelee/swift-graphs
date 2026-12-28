extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Draws the graph with straight edges on an integer grid.
    /// The Planarity trait provides `.chrobakPayne()`.
    ///
    /// - Parameter algorithm: The planar drawing algorithm to use.
    /// - Returns: A drawing assigning integer grid coordinates to every vertex such that no two
    ///   edges cross, or `nil` if the graph is nonplanar or the algorithm rejects the embedding.
    @inlinable
    public func planarDrawing(
        using algorithm: some PlanarDrawingAlgorithm<Self>
    ) -> PlanarDrawing<VertexDescriptor>? {
        algorithm.planarDrawing(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        /// Computes a straight-line planar drawing using the Chrobak-Payne algorithm as the default.
        ///
        /// - Returns: A drawing assigning integer grid coordinates to every vertex such that no two
        ///   edges cross, or `nil` if the graph is not planar.
        @inlinable
        public func planarDrawing() -> PlanarDrawing<VertexDescriptor>? {
            planarDrawing(using: .chrobakPayne())
        }
    }
#endif

/// A protocol for algorithms that compute a straight-line planar drawing of a graph.
public protocol PlanarDrawingAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph & EdgeListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes a straight-line planar drawing of the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to draw.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The drawing, or `nil` if the graph is nonplanar or the algorithm rejects the embedding.
    func planarDrawing(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> PlanarDrawing<Graph.VertexDescriptor>?
}

extension ObservedAlgorithm: PlanarDrawingAlgorithm
where Base: PlanarDrawingAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func planarDrawing(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> PlanarDrawing<Base.Graph.VertexDescriptor>? {
        withObservation(observation) { base, combined in base.planarDrawing(in: graph, observation: combined) }
    }
}

// MARK: - Result Types

/// An integer grid coordinate.
public struct PlanarPoint: Hashable, Sendable {
    /// The horizontal coordinate.
    public let x: Int
    /// The vertical coordinate.
    public let y: Int

    /// Creates a point at `(x, y)`.
    @inlinable
    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

/// A straight-line planar drawing: an assignment of integer grid coordinates to each vertex
/// such that the graph's edges can be drawn as straight segments with no two crossing.
public struct PlanarDrawing<Vertex: Hashable> {
    /// The coordinate assigned to each vertex.
    public let positions: [Vertex: PlanarPoint]

    /// Creates a drawing from a coordinate assignment.
    @inlinable
    public init(positions: [Vertex: PlanarPoint]) {
        self.positions = positions
    }

    /// The coordinate assigned to `vertex`.
    @inlinable
    public func position(of vertex: Vertex) -> PlanarPoint? {
        positions[vertex]
    }

    /// The width of the drawing's bounding box (maximum x-coordinate).
    @inlinable
    public var width: Int {
        positions.values.map(\.x).max() ?? 0
    }

    /// The height of the drawing's bounding box (maximum y-coordinate).
    @inlinable
    public var height: Int {
        positions.values.map(\.y).max() ?? 0
    }
}

extension PlanarDrawing: Sendable where Vertex: Sendable {}

extension PlanarDrawingAlgorithm {
    /// Computes a planar drawing without observing algorithm events.
    @inlinable
    public func planarDrawing(in graph: Graph) -> PlanarDrawing<Graph.VertexDescriptor>? {
        planarDrawing(in: graph, observation: nil)
    }
}
