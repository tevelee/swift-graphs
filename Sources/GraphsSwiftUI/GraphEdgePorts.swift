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

    struct ArrowSettings: Sendable {
        var shape: GraphArrowhead = .filled
        var size: CGFloat = 8
        var inset: CGFloat = 0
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
