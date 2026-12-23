#if canImport(SwiftUI)
    import SwiftUI

    /// Cubic curves that follow each other. Straight lines and corners are curves too, so that all lines can be measured and cut alike.
    struct CurveChain {
        struct Curve {
            var start, control1, control2, end: CGPoint

            init(_ start: CGPoint, _ control1: CGPoint, _ control2: CGPoint, _ end: CGPoint) {
                (self.start, self.control1, self.control2, self.end) = (start, control1, control2, end)
            }

            init(from start: CGPoint, to end: CGPoint) {
                self.init(start, start.toward(end, 1 / 3), start.toward(end, 2 / 3), end)
            }

            /// Splits the curve in two (de Casteljau).
            func split(at t: CGFloat) -> (Curve, Curve) {
                let (a, b, c) = (start.toward(control1, t), control1.toward(control2, t), control2.toward(end, t))
                let (d, e) = (a.toward(b, t), b.toward(c, t))
                let middle = d.toward(e, t)
                return (Curve(start, a, d, middle), Curve(middle, e, c, end))
            }

            func point(at t: CGFloat) -> CGPoint { split(at: t).0.end }

            /// The direction at a position. Curves can start or end at a control point, where it takes a second point to tell.
            func angle(at t: CGFloat) -> CGFloat {
                let (before, after) = split(at: t)
                let behind = [before.control2, before.control1, before.start].first { $0.distance(to: before.end) > 0.001 }
                let ahead = [after.control1, after.control2, after.end].first { $0.distance(to: after.start) > 0.001 }
                let (from, to) = (behind ?? after.start, ahead ?? before.end)
                return atan2(to.y - from.y, to.x - from.x)
            }

            /// How far from a point the curve crosses a line in some direction. Adds every crossing to a list.
            ///
            /// - Parameters:
            ///   - direction: The direction as a vector of length 1.
            ///   - origin: The start of the line.
            ///   - distances: The list. Crossings on the other side of the start are negative.
            func addCrossings(toward direction: CGVector, from origin: CGPoint, to distances: inout [CGFloat]) {
                // A curve stays between its control points. If all of them are on one side of the line, so is the curve.
                let sides = [start, control1, control2, end].map { direction.dx * ($0.y - origin.y) - direction.dy * ($0.x - origin.x) }
                guard let low = sides.min(), let high = sides.max(), low <= 1e-9, high >= -1e-9 else { return }
                let isOnLine = low >= -1e-9 && high <= 1e-9
                if isOnLine || max(start.distance(to: control1), control1.distance(to: control2), control2.distance(to: end)) < 0.001 {
                    for point in [start, end] { distances.append(direction.dx * (point.x - origin.x) + direction.dy * (point.y - origin.y)) }
                } else {
                    let (first, second) = split(at: 0.5)
                    first.addCrossings(toward: direction, from: origin, to: &distances)
                    second.addCrossings(toward: direction, from: origin, to: &distances)
                }
            }

            static let steps = 16

            /// The length up to each of a few positions.
            var lengths: [CGFloat] {
                var lengths: [CGFloat] = [0]
                var last = start
                for step in 1 ... Self.steps {
                    let next = point(at: CGFloat(step) / CGFloat(Self.steps))
                    lengths.append(lengths[step - 1] + last.distance(to: next))
                    last = next
                }
                return lengths
            }
        }

        private(set) var curves: [Curve]

        init(_ curves: [Curve]) {
            // Lines without length come from labels that touch, and from the middle of an animation.
            self.curves = curves.filter { max($0.start.distance(to: $0.control1), $0.start.distance(to: $0.control2), $0.start.distance(to: $0.end)) > 0.001 }
        }

        init(_ path: Path) {
            var curves: [Curve] = []
            var (start, position) = (CGPoint.zero, CGPoint.zero)
            path.forEach { element in
                switch element {
                    case .move(let point): (start, position) = (point, point)
                    case .line(let point):
                        curves.append(Curve(from: position, to: point))
                        position = point
                    case .quadCurve(let point, let control):
                        // A cubic curve has its control points at two thirds of the way to the one of a quadratic curve.
                        curves.append(Curve(position, position.toward(control, 2 / 3), point.toward(control, 2 / 3), point))
                        position = point
                    case .curve(let point, let control1, let control2):
                        curves.append(Curve(position, control1, control2, point))
                        position = point
                    case .closeSubpath:
                        curves.append(Curve(from: position, to: start))
                        position = start
                }
            }
            self.init(curves)
        }

        init(corners: [CGPoint]) { self.init(zip(corners, corners.dropFirst()).map { Curve(from: $0, to: $1) }) }

        /// Straight lines with round corners.
        init(corners: [CGPoint], radius: CGFloat) {
            var corners = corners.reduce(into: [CGPoint]()) { if ($0.last?.distance(to: $1) ?? 1) > 0.001 { $0.append($1) } }
            guard radius > 0, corners.count > 2, let first = corners.first, let last = corners.popLast() else {
                self.init(corners: corners)
                return
            }
            var curves: [Curve] = []
            var position = first
            for (index, corner) in corners.enumerated().dropFirst() {
                let (previous, next) = (corners[index - 1], index + 1 < corners.count ? corners[index + 1] : last)
                let (before, after) = (corner.distance(to: previous), corner.distance(to: next))
                let cut = min(radius, before / 2, after / 2)
                let (entry, exit) = (corner.toward(previous, cut / before), corner.toward(next, cut / after))
                curves.append(Curve(from: position, to: entry))
                // This share makes the best approximation of a quarter circle.
                curves.append(Curve(entry, entry.toward(corner, 0.5523), exit.toward(corner, 0.5523), exit))
                position = exit
            }
            curves.append(Curve(from: position, to: last))
            self.init(curves)
        }

        var length: CGFloat { curves.reduce(0) { $0 + ($1.lengths.last ?? 0) } }

        /// Finds the curve at a distance from the start, and the position on it.
        private func locate(_ distance: CGFloat) -> (index: Int, t: CGFloat)? {
            var rest = max(0, distance)
            for (index, curve) in curves.enumerated() {
                let lengths = curve.lengths
                let length = lengths[Curve.steps]
                if rest <= length {
                    let step = lengths.dropFirst().firstIndex { $0 >= rest } ?? Curve.steps
                    let part = lengths[step] - lengths[step - 1]
                    let share = part > 0 ? (rest - lengths[step - 1]) / part : 0
                    return (index, (CGFloat(step - 1) + share) / CGFloat(Curve.steps))
                }
                rest -= length
            }
            return curves.isEmpty ? nil : (curves.count - 1, 1)
        }

        func point(at distance: CGFloat) -> CGPoint? { locate(distance).map { curves[$0.index].point(at: $0.t) } }

        func angle(at distance: CGFloat) -> CGFloat? { locate(distance).map { curves[$0.index].angle(at: $0.t) } }

        /// The distance to the last crossing with a line that starts at a point, or nil if there is none.
        func lastCrossing(toward direction: CGVector, from origin: CGPoint) -> CGFloat? {
            var distances: [CGFloat] = []
            for curve in curves { curve.addCrossings(toward: direction, from: origin, to: &distances) }
            return distances.filter { $0 >= 0 }.max()
        }

        /// The chain without some length at either end. Empty if nothing is left.
        func trimmed(start: CGFloat, end: CGFloat) -> CurveChain {
            guard start > 0 || end > 0 else { return self }
            let length = length
            guard start + end < length, let from = locate(start), let to = locate(length - end) else { return CurveChain([]) }
            var part = Array(curves[from.index ... to.index])
            // Cut the end first, so that the position of the start stays valid when both are on one curve.
            part[part.count - 1] = part[part.count - 1].split(at: to.t).0
            part[0] = part[0].split(at: from.index == to.index && to.t > 0 ? from.t / to.t : from.t).1
            return CurveChain(part)
        }

        var path: Path {
            var path = Path()
            var position: CGPoint?
            for curve in curves {
                if position != curve.start { path.move(to: curve.start) }
                path.addCurve(to: curve.end, control1: curve.control1, control2: curve.control2)
                position = curve.end
            }
            return path
        }
    }

    extension CGPoint {
        func distance(to other: CGPoint) -> CGFloat { hypot(other.x - x, other.y - y) }

        func toward(_ other: CGPoint, _ share: CGFloat) -> CGPoint {
            CGPoint(x: x + (other.x - x) * share, y: y + (other.y - y) * share)
        }

        static func + (lhs: CGPoint, rhs: CGSize) -> CGPoint { CGPoint(x: lhs.x + rhs.width, y: lhs.y + rhs.height) }
    }
#endif
