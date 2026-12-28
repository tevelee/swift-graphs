#if canImport(SwiftUI)
    import SwiftUI

    /// Fixed attachment points in the source and destination frames.
    /// The x coordinate is measured from the leading edge. Define named ports
    /// as static properties on UnitPoint, or compute them from an edge's data.
    public struct GraphEdgePorts: Sendable {
        /// The outgoing port, or nil to intersect the source outline.
        public var source: UnitPoint?
        /// The incoming port, or nil to intersect the destination outline.
        public var destination: UnitPoint?

        /// Sets either or both attachment points.
        public init(from source: UnitPoint? = nil, to destination: UnitPoint? = nil) {
            self.source = source
            self.destination = destination
        }
    }

    extension GraphDiagramLayout {
        /// Attaches connections to fixed points, such as the top and bottom of a card.
        public func connections(from source: UnitPoint, to destination: UnitPoint) -> Self {
            var result = self
            result.options.ports = GraphEdgePorts(from: source, to: destination)
            return result
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Overrides the layout's ports for individual edges. Return nil for the layout's defaults.
        public func edgePorts(_ ports: @escaping (Edge) -> GraphEdgePorts?) -> Self {
            var result = self
            result.ports = ports
            return result
        }
    }

    extension UnitPoint {
        fileprivate func point(in frame: CGRect) -> CGPoint {
            CGPoint(x: frame.minX + x * frame.width, y: frame.minY + y * frame.height)
        }
    }

    struct EdgeTerminals {
        var blend: RouteBlend?
        var ports: GraphEdgePorts?
        var arrow = ArrowSettings()

        func start(in frame: CGRect, fallback: @autoclosure () -> CGPoint) -> CGPoint {
            ports?.source?.point(in: frame) ?? fallback()
        }

        func end(in frame: CGRect, fallback: @autoclosure () -> CGPoint) -> CGPoint {
            ports?.destination?.point(in: frame) ?? fallback()
        }
    }

    /// The endpoint decoration for directed edges.
    public enum GraphArrowhead: Sendable, CaseIterable {
        /// A solid triangle.
        case filled
        /// A triangle outline pointing to the superclass in a UML inheritance relationship.
        case hollowTriangle
        /// Two thin strokes.
        case open
        /// A notched triangle.
        case chevron
        /// A solid diamond.
        case diamond
        /// A diamond outline at the whole end of a UML aggregation.
        case hollowDiamond
        /// A solid dot.
        case circle
        /// A circle outline, as in UML notation for a provided interface.
        case hollowCircle
        /// A semicircular socket opening toward the destination, as in UML notation for a required interface.
        case halfCircle
        /// Leave the entire connection visible.
        case none
    }

    struct ArrowSettings: Sendable {
        var shape: GraphArrowhead = .filled
        var size: CGFloat = 8
        var inset: CGFloat = 0

        func join(tip: CGPoint, base: CGPoint) -> CGPoint {
            switch shape {
                case .none, .open: tip
                case .chevron: CGPoint(x: base.x + (tip.x - base.x) / 3, y: base.y + (tip.y - base.y) / 3)
                case .halfCircle: CGPoint(x: (base.x + tip.x) / 2, y: (base.y + tip.y) / 2)
                default: base
            }
        }

        func path(tip: CGPoint, base: CGPoint) -> Path {
            let dx = tip.x - base.x
            let dy = tip.y - base.y
            let left = CGPoint(x: base.x - dy / 2, y: base.y + dx / 2)
            let right = CGPoint(x: base.x + dy / 2, y: base.y - dx / 2)
            var path = Path()
            switch shape {
                case .none: return path
                case .open:
                    path.move(to: left)
                    path.addLine(to: tip)
                    path.addLine(to: right)
                    return path.strokedPath(StrokeStyle(lineWidth: min(1.6, hypot(dx, dy) / 4), lineCap: .round, lineJoin: .round))
                case .circle, .hollowCircle:
                    let diameter = hypot(dx, dy)
                    path.addEllipse(in: CGRect(x: tip.x - (dx + diameter) / 2, y: tip.y - (dy + diameter) / 2, width: diameter, height: diameter))
                    if shape == .circle { return path }
                case .halfCircle:
                    path.addRelativeArc(
                        center: tip,
                        radius: hypot(dx, dy) / 2,
                        startAngle: .radians(atan2(dy, dx) + .pi / 2),
                        delta: .degrees(180)
                    )
                case .diamond, .hollowDiamond:
                    path.move(to: tip)
                    path.addLine(to: CGPoint(x: left.x + dx / 2, y: left.y + dy / 2))
                    path.addLine(to: base)
                    path.addLine(to: CGPoint(x: right.x + dx / 2, y: right.y + dy / 2))
                    path.closeSubpath()
                    if shape == .diamond { return path }
                case .filled, .hollowTriangle, .chevron:
                    path.move(to: tip)
                    path.addLine(to: left)
                    if shape == .chevron { path.addLine(to: CGPoint(x: base.x + dx / 3, y: base.y + dy / 3)) }
                    path.addLine(to: right)
                    path.closeSubpath()
                    if shape != .hollowTriangle { return path }
            }

            // Inset the stroke centerline to preserve the requested size and tip clearance.
            let length = hypot(dx, dy)
            guard length > 0 else { return Path() }
            let width = min(1.6, length / 5)
            let scale = 1 - width / length
            let center = CGPoint(x: base.x + dx / 2, y: base.y + dy / 2)
            let inset = CGAffineTransform(translationX: center.x, y: center.y)
                .scaledBy(x: scale, y: scale)
                .translatedBy(x: -center.x, y: -center.y)
            return path.applying(inset).strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

    private enum ArrowKey: EnvironmentKey {
        static let defaultValue = ArrowSettings()
    }

    extension EnvironmentValues {
        var graphArrow: ArrowSettings {
            get { self[ArrowKey.self] }
            set { self[ArrowKey.self] = newValue }
        }
    }

    extension View {
        /// Sets the tip, length and destination clearance in points for directed connections.
        /// Short edges scale the decoration down to preserve the incoming tangent.
        public func graphArrowhead(_ shape: GraphArrowhead, size: CGFloat = 8, inset: CGFloat = 0) -> some View {
            environment(\.graphArrow, ArrowSettings(shape: shape, size: max(0, size), inset: max(0, inset)))
        }
    }
#endif
