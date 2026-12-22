extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Arranges the graph in layers, so that edges point down and few of them cross.
    ///
    /// Use it to draw dependencies, workflows and class hierarchies. The drawing holds positions only. You draw the boxes and lines
    /// with the tools of your platform.
    ///
    /// ```swift
    /// let drawing = modules.layeredDrawing(spacing: 24, layerSpacing: 80) { CGFloat($0.count) * 8 + 16 }
    /// for route in drawing.routes { line(through: route.points) }
    /// for (module, position) in drawing.positions { label(module, centeredAt: position) }
    /// ```
    ///
    /// An edge that closes a cycle points up. Long edges bend to go around the vertices they pass. The number of layers is as low as
    /// possible for the chosen edge directions. The number of crossings is usually low, but not always the lowest possible.
    ///
    /// For a drawing from left to right, pass the heights of the vertices as `width`, and swap `x` and `y`.
    ///
    /// - Parameters:
    ///   - spacing: The space between neighbors in a layer. An edge passes a vertex or another edge at half this distance or more.
    ///   - layerSpacing: The distance between the centers of two layers.
    ///   - width: The width of each vertex. By default, vertices are points.
    /// - Precondition: No spacing or width is negative.
    /// - Returns: The positions of all vertices and the points along each edge.
    /// - Complexity: Each of a limited number of rounds takes O(N log N) time, where N counts the vertices, the edges and the layers that
    ///   edges pass.
    @inlinable
    public func layeredDrawing(
        spacing: Double = 1,
        layerSpacing: Double = 1,
        width: (VertexDescriptor) -> Double = { _ in 0 }
    ) -> LayeredDrawing<VertexDescriptor, EdgeDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        let vertices = Array(cancellation.elements(self.vertices()))
        var numbers: [VertexDescriptor: Int] = [:]
        for (number, vertex) in vertices.enumerated() { numbers[vertex] = number }
        var listed: [EdgeDescriptor] = []
        var links: [LayeredDrawingCore.Link] = []
        for edge in cancellation.elements(edges()) {
            guard let source = source(of: edge).flatMap({ numbers[$0] }), let destination = destination(of: edge).flatMap({ numbers[$0] })
            else { continue }
            listed.append(edge)
            links.append(.init(from: source, to: destination))
        }
        guard !cancellation.hasRunOut else { return .init(layers: [], positions: [:], routes: [], width: 0, height: 0) }

        var core = LayeredDrawingCore(widths: vertices.map(width), links: links, spacing: spacing, layerSpacing: layerSpacing)
        core.arrange { cancellation.hasRunOut }
        guard !cancellation.hasRunOut else { return .init(layers: [], positions: [:], routes: [], width: 0, height: 0) }

        var positions: [VertexDescriptor: DrawingPoint] = [:]
        for (number, vertex) in vertices.enumerated() { positions[vertex] = core.point(number) }
        return LayeredDrawing(
            layers: core.vertexLayers.map { $0.map { vertices[$0] } },
            positions: positions,
            routes: zip(listed, links).map { edge, link in
                .init(edge: edge, points: core.points(along: link), isReversed: core.pointsUp(link))
            },
            width: core.width,
            height: core.height
        )
    }
}

/// A position in a drawing. The vertical coordinate grows downward, as on a screen.
public struct DrawingPoint: Hashable, Sendable {
    /// The distance from the left edge of the drawing.
    public var x: Double
    /// The distance from the first layer.
    public var y: Double

    /// Creates a point.
    @inlinable
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// Positions for the vertices and edges of a graph, in layers from top to bottom.
///
/// Create it with ``IncidenceGraph/layeredDrawing(spacing:layerSpacing:width:)``.
public struct LayeredDrawing<Vertex: Hashable, Edge> {
    /// The points along one edge.
    public struct Route {
        /// The edge in the graph.
        public let edge: Edge

        /// The center of the source, one point in each layer that the edge passes, and the center of the destination.
        ///
        /// Parallel edges share their points, also when they point in opposite directions. A loop has only the center of its vertex.
        /// For smooth lines, join the points with curves that start and end vertically.
        public let points: [DrawingPoint]

        /// Whether the edge points up, because it closes a cycle.
        public let isReversed: Bool

        @usableFromInline
        init(edge: Edge, points: [DrawingPoint], isReversed: Bool) {
            self.edge = edge
            self.points = points
            self.isReversed = isReversed
        }
    }

    /// The vertices of each layer from left to right, starting with the top layer.
    public let layers: [[Vertex]]

    /// The center of each vertex.
    public let positions: [Vertex: DrawingPoint]

    /// The routes of all edges, in the order the graph lists the edges.
    public let routes: [Route]

    /// The width of the drawing, including the widths of the vertices.
    public let width: Double

    /// The distance between the centers of the first and the last layer.
    public let height: Double

    @usableFromInline
    init(layers: [[Vertex]], positions: [Vertex: DrawingPoint], routes: [Route], width: Double, height: Double) {
        self.layers = layers
        self.positions = positions
        self.routes = routes
        self.width = width
        self.height = height
    }
}

extension LayeredDrawing: Sendable where Vertex: Sendable, Edge: Sendable {}
extension LayeredDrawing: Equatable where Edge: Equatable {}
extension LayeredDrawing: Hashable where Edge: Hashable {}
extension LayeredDrawing.Route: Sendable where Edge: Sendable {}
extension LayeredDrawing.Route: Equatable where Edge: Equatable {}
extension LayeredDrawing.Route: Hashable where Edge: Hashable {}
