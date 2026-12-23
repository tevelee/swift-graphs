#if canImport(SwiftUI)
    import SwiftUI

    /// Where a ``GraphDiagram`` puts its labels.
    ///
    /// Choose one of the built-in arrangements, or compute the positions yourself with ``custom(_:)``.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphArrangement<Vertex: Hashable> {
        enum Kind {
            case layered(LayerOptions, toward: Edge)
            case circular(spacing: CGFloat)
            case fixed((Vertex) -> CGPoint)
            case custom(([Vertex]) -> CustomPlacement)
        }

        let kind: Kind

        /// Where a label goes if another one in its layer is larger.
        public enum LayerAlignment: Hashable, Sendable {
            /// Next to the previous layer.
            case start
            /// In the middle of the layer.
            case center
            /// Next to the following layer.
            case end
        }

        /// Where lines meet a label.
        public enum LineAttachment: Hashable, Sendable {
            /// All in the middle.
            case center
            /// Next to each other, in the order of the labels at the other end.
            case spread
        }

        /// Puts each vertex below everything that leads to it, or on another side of your choice.
        ///
        /// Use it for dependencies, workflows and family trees. An edge that closes a cycle points the other way. The labels keep the
        /// spacing whatever size they have, and long edges go around the labels they pass.
        ///
        /// - Parameters:
        ///   - edge: The side to which the edges point. Leading and trailing follow the reading direction.
        ///   - spacing: The space between neighbors in a layer.
        ///   - layerSpacing: The space between two layers. The lines and arrowheads need some of it.
        ///   - alignment: Where a label goes if another one in its layer is larger.
        ///   - attachment: Where lines meet a label.
        /// - Returns: An arrangement in layers.
        public static func layered(
            toward edge: Edge = .bottom,
            spacing: CGFloat = 24,
            layerSpacing: CGFloat = 48,
            alignment: LayerAlignment = .center,
            attachment: LineAttachment = .center
        ) -> Self {
            precondition(spacing >= 0 && layerSpacing >= 0, "The spacing cannot be negative")
            let shift: CGFloat = alignment == .start ? -0.5 : alignment == .end ? 0.5 : 0
            let options = LayerOptions(spacing: spacing, layerSpacing: layerSpacing, alignment: shift, spreadsLines: attachment == .spread)
            return Self(kind: .layered(options, toward: edge))
        }

        /// Puts the vertices on a circle, clockwise in the order of the graph. The first one is at the top.
        ///
        /// Use it for small networks in which every vertex has the same rank.
        ///
        /// - Parameter spacing: The space between neighbors. The circle is as small as it allows.
        /// - Returns: An arrangement in a circle.
        public static func circular(spacing: CGFloat = 24) -> Self {
            Self(kind: .circular(spacing: spacing))
        }

        /// Puts each vertex at a position of your choice, such as a place on a map.
        ///
        /// - Parameter position: The center of the label, measured from the top left corner of the diagram.
        /// - Returns: An arrangement with your positions.
        public static func fixed(_ position: @escaping (Vertex) -> CGPoint) -> Self {
            Self(kind: .fixed(position))
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphArrangement where Vertex: Sendable {
        /// Computes the positions from the graph and the sizes of the labels.
        ///
        /// ```swift
        /// GraphDiagram(steps, arrangement: .custom { placement in
        ///     var y = 0.0
        ///     for step in placement.vertices {
        ///         let size = placement.size(of: step)
        ///         placement.place(step, at: CGPoint(x: 100, y: y + size.height / 2))
        ///         y += size.height + 16
        ///     }
        /// })
        /// ```
        ///
        /// Lines are straight unless you pass points for them to ``GraphPlacement/route(_:through:)``.
        ///
        /// - Parameter place: Sets the positions. SwiftUI can call it on any thread, and again whenever a label changes its size.
        /// - Returns: An arrangement with your positions.
        public static func custom(_ place: @escaping @Sendable (inout GraphPlacement<Vertex>) -> Void) -> Self {
            Self(
                kind: .custom { vertices in
                    CustomPlacement { sizes, links in
                        var placement = GraphPlacement(vertices: vertices, sizes: sizes, links: links)
                        place(&placement)
                        return (placement.centers, placement.routes)
                    }
                }
            )
        }
    }

    /// The labels and edges that a custom ``GraphArrangement`` puts in place.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphPlacement<Vertex: Hashable> {
        /// An edge to route.
        public struct Edge {
            /// The vertex the edge leaves.
            public let source: Vertex
            /// The vertex the edge enters.
            public let destination: Vertex
            fileprivate let index: Int
        }

        /// The vertices in the order of the graph.
        public let vertices: [Vertex]

        /// The edges in the order of the graph.
        public let edges: [Edge]

        private let numbers: [Vertex: Int]
        private let sizes: [CGSize]
        fileprivate private(set) var centers: [CGPoint]
        fileprivate private(set) var routes: [[CGPoint]]

        fileprivate init(vertices: [Vertex], sizes: [CGSize], links: [DiagramInput.Link]) {
            self.vertices = vertices
            self.sizes = sizes
            numbers = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
            edges = links.enumerated().map { Edge(source: vertices[$1.source], destination: vertices[$1.destination], index: $0) }
            centers = vertices.map { _ in .zero }
            routes = links.map { _ in [] }
        }

        /// The size of a label. It is zero for a vertex that is not in the graph.
        public func size(of vertex: Vertex) -> CGSize { numbers[vertex].map { sizes[$0] } ?? .zero }

        /// Puts the center of a label at a point, measured from the top left corner of the diagram.
        ///
        /// Labels without a position stay in the corner.
        public mutating func place(_ vertex: Vertex, at point: CGPoint) {
            if let index = numbers[vertex] { centers[index] = point }
        }

        /// Leads the line of an edge through some points, between its two labels.
        public mutating func route(_ edge: Edge, through points: [CGPoint]) { routes[edge.index] = points }
    }
#endif
