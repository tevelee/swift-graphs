#if canImport(SwiftUI)
    import SwiftUI

    /// The settings of a layered arrangement that do not depend on the direction.
    struct LayerOptions: Equatable, Sendable {
        var spacing: CGFloat
        var layerSpacing: CGFloat
        /// From -0.5 for the start of a layer to 0.5 for its end.
        var alignment: CGFloat
        var spreadsLines: Bool
    }

    /// Positions that a closure computes. A closure cannot be compared, so each instance is only equal to itself.
    struct CustomPlacement: Equatable, Sendable {
        private final class Token: Sendable {}

        private let token = Token()
        let place: @Sendable ([CGSize], [DiagramInput.Link]) -> (centers: [CGPoint], routes: [[CGPoint]])

        init(place: @escaping @Sendable ([CGSize], [DiagramInput.Link]) -> (centers: [CGPoint], routes: [[CGPoint]])) { self.place = place }

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.token === rhs.token }
    }

    /// Everything that decides where labels and lines go. Vertices are numbers from zero.
    struct DiagramInput: Equatable, Sendable {
        /// The direction of the edges on the screen, whatever the reading direction.
        enum Direction: Equatable, Sendable {
            case down, up, right, left

            var isHorizontal: Bool { self == .left || self == .right }
        }

        enum Placement: Equatable, Sendable {
            case layered(LayerOptions, Direction)
            case circular(spacing: CGFloat)
            case fixed([CGPoint])
            case custom(CustomPlacement)
        }

        struct Link: Hashable, Sendable {
            let source, destination: Int
            var isLoop: Bool { source == destination }
        }

        var placement: Placement
        var links: [Link]
        var sizes: [CGSize] = []
        var outlines: [GraphVertexOutline] = []
        /// How far each label is from its regular position. Empty if no label has moved.
        var offsets: [CGSize] = []
    }

    /// Tells apart the edges that connect the same two vertices.
    struct Lanes {
        struct Lane {
            let index: Int
            let count: Int
            /// Whether the edge leaves the vertex with the lower number.
            let isForward: Bool

            func offset(step: CGFloat) -> CGFloat { (CGFloat(index) - CGFloat(count - 1) / 2) * step }
        }

        private var lanes: [Lane] = []
        /// The number of loops at each vertex that has one.
        private(set) var loops: [Int: Int] = [:]

        init(_ links: [DiagramInput.Link]) {
            func pair(_ link: DiagramInput.Link) -> DiagramInput.Link {
                .init(source: min(link.source, link.destination), destination: max(link.source, link.destination))
            }
            let counts = Dictionary(links.map { (pair($0), 1) }, uniquingKeysWith: +)
            var next: [DiagramInput.Link: Int] = [:]
            for link in links {
                let index = next[pair(link), default: 0]
                next[pair(link)] = index + 1
                lanes.append(Lane(index: index, count: counts[pair(link)] ?? 1, isForward: link.source <= link.destination))
                if link.isLoop { loops[link.source] = index + 1 }
            }
        }

        subscript(link: Int) -> Lane { lanes[link] }
    }
#endif
