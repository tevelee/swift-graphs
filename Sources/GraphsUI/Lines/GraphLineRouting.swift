#if canImport(SwiftUI)
    import SwiftUI

    /// The way a ``GraphLine`` takes between its points.
    ///
    /// The vertices, and the ``GraphLayout`` around them, decide which points a line passes. The routing connects these points:
    ///
    /// ```swift
    /// /// Waves around the straight line.
    /// struct WavyRouting: GraphLineRouting {
    ///     func path(for configuration: Configuration) -> Path {
    ///         let (start, end) = (configuration.start, configuration.end)
    ///         let (dx, dy) = (end.x - start.x, end.y - start.y)
    ///         return Path { path in
    ///             path.move(to: start)
    ///             for step in 1...40 {
    ///                 let share = CGFloat(step) / 40
    ///                 let wave = sin(share * 6 * .pi) * 0.05
    ///                 path.addLine(to: CGPoint(x: start.x + share * dx - wave * dy, y: start.y + share * dy + wave * dx))
    ///             }
    ///         }
    ///     }
    /// }
    ///
    /// GraphDiagram(rivers).graphEdgeStyle(.line(.blue, routing: WavyRouting()))
    /// ```
    ///
    /// Arrowheads, labels and gaps follow whatever path you return. In a file that also imports `Graphs`, write `SwiftUI.Path`, because the library
    /// has a type with the name `Path`, too.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public protocol GraphLineRouting: Sendable {
        /// The points that a line connects.
        typealias Configuration = GraphLineRoutingConfiguration

        /// Creates the path of a line, from the source to the destination.
        ///
        /// SwiftUI can call it on any thread, and for every step of an animation.
        func path(for configuration: Configuration) -> Path
    }

    /// The points that a ``GraphLineRouting`` connects.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphLineRoutingConfiguration: Sendable {
        /// The points that the line passes, from the source to the destination. There are at least two.
        ///
        /// For a loop, they are the corners of a rectangle: two on the vertex, with two away from it in between.
        public let points: [CGPoint]

        /// The direction in which the line should pass each of the points, or nil if any direction will do.
        ///
        /// There are as many directions as points. The first one tells how the line should leave the source, and the last one how it should enter
        /// the destination. In layers, all of them point to the next layer.
        public let directions: [CGVector?]

        /// Whether the line leads back to the vertex it leaves.
        public let isLoop: Bool

        /// The point where the line leaves the source.
        public var start: CGPoint { points[0] }

        /// The point where the line enters the destination.
        public var end: CGPoint { points[points.count - 1] }
    }

    // MARK: - Built-in routes

    /// Smooth curves. In layers, they leave and enter the vertices at a right angle.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct CurvedGraphLineRouting: GraphLineRouting, Hashable {
        /// Creates smooth curves.
        public init() {}

        public func path(for configuration: Configuration) -> Path {
            let points = configuration.points
            guard !configuration.isLoop else { return loop(points) }
            return Path { path in
                path.move(to: points[0])
                for index in 1 ..< points.count {
                    let (start, end) = (points[index - 1], points[index])
                    let first = pull(at: index - 1, from: start, to: end, configuration)
                    let last = pull(at: index, from: start, to: end, configuration)
                    path.addCurve(to: end, control1: start + first, control2: end + CGSize(width: -last.width, height: -last.height))
                }
            }
        }

        /// How far the curve between two points follows its direction at one of them.
        private func pull(at index: Int, from start: CGPoint, to end: CGPoint, _ configuration: Configuration) -> CGSize {
            let points = configuration.points
            guard let direction = configuration.directions[index] else {
                // Pass the point in the direction of its neighbors (Catmull and Rom).
                let (before, after) = (points[max(index - 1, 0)], points[min(index + 1, points.count - 1)])
                let share: CGFloat = index == 0 || index == points.count - 1 ? 1 / 3 : 1 / 6
                return CGSize(width: (after.x - before.x) * share, height: (after.y - before.y) * share)
            }
            // If someone moved the destination in front of the source, the line still leaves and enters on the usual sides.
            let ahead = (end.x - start.x) * direction.dx + (end.y - start.y) * direction.dy
            let distance = ahead > 0 ? ahead / 2 : min(40, -ahead / 2)
            return CGSize(width: direction.dx * distance, height: direction.dy * distance)
        }

        /// A curve gets three quarters of the way to its control points.
        fileprivate func loop(_ corners: [CGPoint]) -> Path {
            guard corners.count == 4 else { return StraightGraphLineRouting().path(through: corners) }
            return Path { path in
                path.move(to: corners[0])
                path.addCurve(
                    to: corners[3],
                    control1: corners[0].toward(corners[1], 4 / 3),
                    control2: corners[3].toward(corners[2], 4 / 3)
                )
            }
        }
    }

    /// Straight lines, with a corner where the line goes around a vertex.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct StraightGraphLineRouting: GraphLineRouting, Hashable {
        /// Creates straight lines.
        public init() {}

        public func path(for configuration: Configuration) -> Path { path(through: configuration.points) }

        fileprivate func path(through points: [CGPoint]) -> Path { Path { $0.addLines(points) } }
    }

    /// Horizontal and vertical lines.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct SteppedGraphLineRouting: GraphLineRouting, Hashable {
        /// The radius of the corners. Zero stands for sharp corners.
        public var cornerRadius: CGFloat

        /// Creates horizontal and vertical lines.
        ///
        /// - Parameter cornerRadius: The radius of the corners. Pass zero for sharp corners.
        public init(cornerRadius: CGFloat = 8) { self.cornerRadius = cornerRadius }

        public func path(for configuration: Configuration) -> Path {
            let points = configuration.points
            guard !configuration.isLoop else { return CurveChain(corners: points, radius: cornerRadius).path }
            func isHorizontal(_ direction: CGVector?) -> Bool? { direction.map { abs($0.dx) > abs($0.dy) } }
            var corners = [points[0]]
            for index in 1 ..< points.count {
                let (start, end) = (points[index - 1], points[index])
                let (departure, arrival) = (isHorizontal(configuration.directions[index - 1]), isHorizontal(configuration.directions[index]))
                let isAcross = departure ?? arrival ?? (abs(end.x - start.x) > abs(end.y - start.y))
                if isAcross == (arrival ?? isAcross) {
                    let middle = start.toward(end, 0.5)
                    corners +=
                        isAcross
                        ? [CGPoint(x: middle.x, y: start.y), CGPoint(x: middle.x, y: end.y)]
                        : [CGPoint(x: start.x, y: middle.y), CGPoint(x: end.x, y: middle.y)]
                } else {
                    // The line enters at a right angle to the side it leaves. That takes a single corner.
                    corners.append(isAcross ? CGPoint(x: end.x, y: start.y) : CGPoint(x: start.x, y: end.y))
                }
                corners.append(end)
            }
            return CurveChain(corners: corners, radius: cornerRadius).path
        }
    }

    /// A single arc, which does not go around vertices.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct ArcGraphLineRouting: GraphLineRouting, Hashable {
        /// How far the arc is from a straight line, as a share of the distance.
        public var bend: CGFloat

        /// Creates an arc.
        ///
        /// - Parameter bend: How far the arc is from a straight line, as a share of the distance. Negative values bend to the other side.
        public init(bend: CGFloat = 0.15) { self.bend = bend }

        public func path(for configuration: Configuration) -> Path {
            guard !configuration.isLoop else { return CurvedGraphLineRouting().loop(configuration.points) }
            let (start, end) = (configuration.start, configuration.end)
            // A quadratic curve gets halfway to its control point.
            let side = CGSize(width: (end.y - start.y) * 2 * bend, height: (start.x - end.x) * 2 * bend)
            return Path { path in
                path.move(to: start)
                path.addQuadCurve(to: end, control: start.toward(end, 0.5) + side)
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLineRouting where Self == CurvedGraphLineRouting {
        /// Smooth curves. In layers, they leave and enter the vertices at a right angle. This is the default.
        public static var curved: Self { .init() }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLineRouting where Self == StraightGraphLineRouting {
        /// Straight lines, with a corner where the line goes around a vertex.
        public static var straight: Self { .init() }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLineRouting where Self == SteppedGraphLineRouting {
        /// Horizontal and vertical lines.
        ///
        /// - Parameter cornerRadius: The radius of the corners. Pass zero for sharp corners.
        /// - Returns: A route of horizontal and vertical lines.
        public static func stepped(cornerRadius: CGFloat = 8) -> Self { .init(cornerRadius: cornerRadius) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLineRouting where Self == ArcGraphLineRouting {
        /// A single arc, which does not go around vertices. It suits circles and maps.
        ///
        /// - Parameter bend: How far the arc is from a straight line, as a share of the distance. Negative values bend to the other side.
        /// - Returns: A route along an arc.
        public static func arc(bend: CGFloat = 0.15) -> Self { .init(bend: bend) }
    }
#endif
