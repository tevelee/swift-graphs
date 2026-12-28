#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension View {
        /// Scrubs between two edge shapes. Zero uses the first route and one the second.
        /// For automatic interpolation, change `graphEdgeRouting(_:)` inside `withAnimation`.
        public func graphEdgeRouting(from start: GraphEdgeRouting, to end: GraphEdgeRouting, progress: CGFloat) -> some View {
            environment(\.graphEdgeRouting, RouteBlend(from: start, to: end, progress: progress))
        }
    }

    // Two independent weights leave room for the direct route. An interrupted
    // animation can head for the third route from any intermediate shape.
    struct RouteBlend: Sendable {
        typealias Weights = AnimatablePair<CGFloat, CGFloat>
        let curved: CGFloat
        let orthogonal: CGFloat

        init(_ routing: GraphEdgeRouting) {
            curved = routing == .curved ? 1 : 0
            orthogonal = routing == .orthogonal ? 1 : 0
        }

        init(from start: GraphEdgeRouting, to end: GraphEdgeRouting, progress: CGFloat) {
            let from = Self(start).weights
            let delta = Self(end).weights - from
            self.init(from + delta.scaled(by: Double(min(max(0, progress), 1))))
        }

        init(_ weights: Weights) {
            let a = max(0, weights.first)
            let b = max(0, weights.second)
            let scale = max(1, a + b)
            curved = a / scale
            orthogonal = b / scale
        }

        var weights: Weights { Weights(curved, orthogonal) }
        var direct: CGFloat { max(0, 1 - curved - orthogonal) }
        var routing: GraphEdgeRouting {
            if direct >= max(curved, orthogonal) { return .direct }
            return curved > orthogonal ? .curved : .orthogonal
        }

        var isIntermediate: Bool { max(direct, curved, orthogonal) < 1 }

        func interpolate(_ build: (GraphEdgeRouting) -> EdgeRoute, arrow: ArrowSettings) -> EdgeRoute {
            let parts: [(GraphEdgeRouting, CGFloat)] = [(.direct, direct), (.curved, curved), (.orthogonal, orthogonal)]
            var path = CubicRoute()
            var shaft = CubicRoute()
            var length: CGFloat = 0
            for (mode, weight) in parts where weight > 0 {
                let route = build(mode)
                path.add(route.path, weight: weight)
                shaft.add(route.shaft, weight: weight)
                length += route.headLength * weight
            }
            // Ease sharp corners while the orthogonal legs are in motion.
            let smoothing = 4 * orthogonal * (1 - orthogonal)
            path.smoothJoins(by: smoothing)
            shaft.smoothJoins(by: smoothing)
            // Rebuild the tip on the incoming tangent. Interpolating a filled
            // triangle's corners would make it narrower during a turn.
            let tip = path.end
            let vector = shaft.tangent
            let scale = length / max(hypot(vector.x, vector.y), 0.0001)
            let base = CGPoint(x: tip.x - vector.x * scale, y: tip.y - vector.y * scale)
            let join = arrow.shape.join(tip: tip, base: base)
            shaft.moveEnd(to: join)
            return EdgeRoute(
                start: path.start,
                end: tip,
                path: path.path,
                shaft: shaft.path,
                midpoint: path.midpoint,
                shaftMidpoint: shaft.midpoint,
                arrowhead: arrow.shape.path(tip: tip, base: base),
                headLength: length
            )
        }
    }

    // Keep the availability on the conformance. SwiftUI otherwise uses the
    // legacy View implementation for the package’s older deployment targets.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct AnimatedRoutes<Content: View>: View, Animatable {
        var animatableData: RouteBlend.Weights
        let content: (RouteBlend) -> Content

        var body: some View { content(RouteBlend(animatableData)) }
    }

    // A single quadratic or cubic and a three-leg elbow can all be expressed
    // exactly as three cubics. The shared parameterization keeps corners stable.
    private struct CubicRoute {
        private var points = Array(repeating: CGPoint.zero, count: 10)

        var start: CGPoint { points[0] }
        var end: CGPoint { points[9] }
        var tangent: CGPoint { CGPoint(x: end.x - points[8].x, y: end.y - points[8].y) }
        var midpoint: CGPoint {
            CGPoint(
                x: (points[3].x + 3 * points[4].x + 3 * points[5].x + points[6].x) / 8,
                y: (points[3].y + 3 * points[4].y + 3 * points[5].y + points[6].y) / 8
            )
        }
        var path: Path {
            var result = Path()
            result.move(to: start)
            for i in [3, 6, 9] { result.addCurve(to: points[i], control1: points[i - 2], control2: points[i - 1]) }
            return result
        }

        mutating func smoothJoins(by amount: CGFloat) {
            for i in [3, 6] {
                let left = points[i - 1]
                let right = points[i + 1]
                let dx = (right.x - left.x) / 2
                let dy = (right.y - left.y) / 2
                let corner = points[i]
                points[i - 1] = mix(left, CGPoint(x: corner.x - dx, y: corner.y - dy), amount)
                points[i + 1] = mix(right, CGPoint(x: corner.x + dx, y: corner.y + dy), amount)
            }
        }

        mutating func moveEnd(to point: CGPoint) {
            let vector = tangent
            points[9] = point
            points[8] = CGPoint(x: point.x - vector.x, y: point.y - vector.y)
        }

        mutating func add(_ path: Path, weight: CGFloat) {
            var cursor = CGPoint.zero
            var index = 0
            func append(_ point: CGPoint) {
                points[index].x += point.x * weight
                points[index].y += point.y * weight
                index += 1
            }
            func addCurve(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) {
                // A subcurve's two control points follow from its endpoint derivatives.
                for third in 0 ..< 3 {
                    let t = CGFloat(third) / 3
                    let u = CGFloat(third + 1) / 3
                    let left = mix(mix(a, b, t), mix(b, c, t), t)
                    let right = mix(mix(b, c, t), mix(c, d, t), t)
                    let nextLeft = mix(mix(a, b, u), mix(b, c, u), u)
                    let nextRight = mix(mix(b, c, u), mix(c, d, u), u)
                    append(mix(left, right, u))
                    append(mix(nextLeft, nextRight, t))
                    append(mix(nextLeft, nextRight, u))
                }
            }
            path.forEach { element in
                switch element {
                    case .move(let point):
                        cursor = point
                        append(point)
                    case .line(let point):
                        append(mix(cursor, point, 1 / 3))
                        append(mix(cursor, point, 2 / 3))
                        append(point)
                        cursor = point
                    case .quadCurve(let point, let control):
                        addCurve(cursor, mix(cursor, control, 2 / 3), mix(point, control, 2 / 3), point)
                    case .curve(let point, let first, let second):
                        addCurve(cursor, first, second, point)
                    case .closeSubpath: break
                }
            }
        }
    }

    private func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
#endif
