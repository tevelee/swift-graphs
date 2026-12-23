#if canImport(SwiftUI)
    import SwiftUI

    /// Puts the vertices on a circle, clockwise in the order of the graph. The first one is at the top.
    ///
    /// Use it for small networks in which every vertex has the same rank.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct CircularGraphLayout: GraphLayout, Hashable {
        /// The space between neighbors. The circle is as small as it allows.
        public var spacing: CGFloat

        /// Creates a layout in a circle.
        public init(spacing: CGFloat = 24) { self.spacing = spacing }

        public func arrange(_ placement: inout GraphPlacement) {
            let vertices = placement.vertices
            guard !vertices.isEmpty else { return }
            let step = 2 * CGFloat.pi / CGFloat(vertices.count)
            // Two vertices cannot overlap if their centers are farther apart than half of both diagonals.
            let diagonals = vertices.map { hypot($0.size.width, $0.size.height) }
            var distance: CGFloat = 0
            for (index, diagonal) in diagonals.enumerated() {
                let next = diagonals[(index + 1) % diagonals.count]
                distance = max(distance, (diagonal + next) / 2 + spacing)
            }
            let radius = vertices.count > 1 ? distance / (2 * sin(step / 2)) : 0
            var centers: [CGPoint] = []
            var corner = CGPoint.zero
            for (index, vertex) in vertices.enumerated() {
                let angle = step * CGFloat(index)
                let center = CGPoint(x: radius * sin(angle), y: -radius * cos(angle))
                centers.append(center)
                corner.x = min(corner.x, center.x - vertex.size.width / 2)
                corner.y = min(corner.y, center.y - vertex.size.height / 2)
            }
            for (vertex, center) in zip(vertices, centers) {
                placement.place(vertex, at: CGPoint(x: center.x - corner.x, y: center.y - corner.y))
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLayout where Self == CircularGraphLayout {
        /// Puts the vertices on a circle, clockwise in the order of the graph. The first one is at the top.
        ///
        /// - Parameter spacing: The space between neighbors. The circle is as small as it allows.
        /// - Returns: A layout in a circle.
        public static func circular(spacing: CGFloat = 24) -> Self { .init(spacing: spacing) }
    }
#endif
