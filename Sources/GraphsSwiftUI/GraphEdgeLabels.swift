#if canImport(SwiftUI)
    import SwiftUI

    /// A preferred position on the visible line, measured from the source.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphEdgeLabelPosition: Sendable {
        let fraction: CGFloat
        let offset: CGSize
        let followsEdge: Bool

        /// The fraction is clamped to 0...1. The offset is in diagram points.
        /// With `followsEdge`, text follows the local tangent and stays upright.
        public init(_ fraction: CGFloat = 0.5, offset: CGSize = .zero, followsEdge: Bool = false) {
            self.fraction = min(1, max(0, fraction))
            self.offset = offset
            self.followsEdge = followsEdge
        }

        func resolve(on route: EdgeRoute, directed: Bool, size: CGSize, avoiding obstacles: [CGRect]) -> EdgeLabelPlacement {
            let path = directed ? route.shaft : route.path
            func point(_ amount: CGFloat) -> CGPoint {
                path.trimmedPath(from: 0, to: amount).currentPoint ?? route.start
            }
            let before = point(max(0, fraction - 0.002))
            let after = point(min(1, fraction + 0.002))
            let dx = after.x - before.x
            let dy = after.y - before.y
            let angle = followsEdge ? atan2(dx < 0 ? -dy : dy, abs(dx)) : 0
            let width = abs(cos(angle)) * size.width + abs(sin(angle)) * size.height
            let height = abs(sin(angle)) * size.width + abs(cos(angle)) * size.height
            let target = point(fraction)
            var rect = CGRect(x: target.x + offset.width - width / 2, y: target.y + offset.height - height / 2, width: width, height: height)
            // Move across the route, keeping the requested progress along its dominant axis.
            let vertical = abs(dx) >= abs(dy)
            let shift = clearance(for: rect, movingVertically: vertical, obstacles: obstacles)
            rect = rect.offsetBy(dx: vertical ? 0 : shift, dy: vertical ? shift : 0)
            return EdgeLabelPlacement(bounds: rect, angle: .radians(Double(angle)))
        }

        // Find the closest free offset on either side of the proposed center.
        private func clearance(for rect: CGRect, movingVertically: Bool, obstacles: [CGRect]) -> CGFloat {
            var intervals: [ClosedRange<CGFloat>] = []
            for obstacle in obstacles {
                let box = obstacle.insetBy(dx: -5, dy: -5)
                if movingVertically {
                    guard box.minX < rect.maxX && rect.minX < box.maxX else { continue }
                    intervals.append((box.minY - rect.maxY) ... (box.maxY - rect.minY))
                } else {
                    guard box.minY < rect.maxY && rect.minY < box.maxY else { continue }
                    intervals.append((box.minX - rect.maxX) ... (box.maxX - rect.minX))
                }
            }
            guard intervals.contains(where: { $0.contains(0) }) else { return 0 }
            intervals.sort { $0.lowerBound < $1.lowerBound }
            var lower = intervals[0].lowerBound
            var upper = intervals[0].upperBound
            for interval in intervals.dropFirst() {
                if interval.lowerBound > upper {
                    if upper >= 0 { break }
                    lower = interval.lowerBound
                }
                upper = max(upper, interval.upperBound)
            }
            return -lower <= upper ? lower : upper
        }
    }

    struct EdgeLabelPlacement {
        let bounds: CGRect
        let angle: Angle
        var center: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Measures labels, reserves their space and places them along each visible edge.
        /// Overlaps with vertices, arrowheads and earlier labels move the caption
        /// across the edge. Styles calling `configuration.stroke` use the result.
        /// The diagram builds a hidden copy to measure each caption, so keep
        /// side effects and state outside the label builder.
        public func edgeLabelPosition(_ fraction: CGFloat = 0.5, offset: CGSize = .zero, followsEdge: Bool = false) -> Self {
            edgeLabelPosition { _ in GraphEdgeLabelPosition(fraction, offset: offset, followsEdge: followsEdge) }
        }

        /// Supplies a preferred position for each edge descriptor.
        public func edgeLabelPosition(_ position: @escaping (Edge) -> GraphEdgeLabelPosition) -> Self {
            var result = self
            result.labelPosition = position
            return result
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct EdgeLabelPlan {
        let positions: [GraphEdgeLabelPosition]
        let terminals: [EdgeTerminals]
        let directed: Bool
        let outlines: [AnyShape]
        let routing: GraphEdgeRouting

        func resolve(_ placement: GraphDiagramPlacement, frames: [CGRect], sizes: [CGSize]) -> [EdgeLabelPlacement] {
            let routes = placement.routes.enumerated().map { index, edge in
                EdgeRoute(
                    source: frames[edge.source],
                    destination: frames[edge.destination],
                    lane: edge.lane,
                    isLoop: edge.source == edge.destination,
                    bypass: edge.bypass,
                    axis: placement.axis,
                    routing: routing,
                    outline: outlines[edge.source],
                    destinationOutline: outlines[edge.destination],
                    terminals: terminals[index]
                )
            }
            return resolve(routes, frames: frames, sizes: sizes)
        }

        func resolve(_ routes: [EdgeRoute?], frames: [CGRect], sizes: [CGSize]) -> [EdgeLabelPlacement] {
            var occupied = frames
            if directed { occupied.append(contentsOf: routes.compactMap { $0?.arrowhead.boundingRect }) }
            return routes.enumerated().map { index, route in
                guard let route else { return EdgeLabelPlacement(bounds: .zero, angle: .zero) }
                let label = positions[index].resolve(on: route, directed: directed, size: sizes[index], avoiding: occupied)
                if !label.bounds.isEmpty { occupied.append(label.bounds) }
                return label
            }
        }
    }
#endif
