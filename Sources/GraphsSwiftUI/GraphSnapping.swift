#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphInteraction {
        func dragContext() -> some ViewModifier {
            #if os(tvOS)
                EmptyModifier()
            #else
                DragContext<Vertex>(enabled: usesSnapping)
            #endif
        }
    }

    #if !os(tvOS)
        @available(macOS 13, iOS 16, watchOS 9, *)
        extension GraphDiagram {
            /// Snaps the dragged vertex's center to the intersections of a `GraphGrid`
            /// with the same spacing. This leaves the background up to the caller.
            public func snapToGrid(spacing: CGFloat = 16) -> Self {
                precondition(spacing.isFinite)
                var result = self
                result.interaction.gridSpacing = max(4, spacing)
                return result
            }

            /// Aligns dragged vertex centers with nearby rows and columns. Shows
            /// a guide along each matched axis. A match takes priority over grid
            /// snapping on that axis. Distances are in unscaled diagram points.
            public func vertexAlignmentGuides(tolerance: CGFloat = 6) -> Self {
                precondition(tolerance >= 0 && tolerance.isFinite)
                var result = self
                result.interaction.alignmentTolerance = tolerance
                return result
            }
        }

        // Measure the layout frames outside the offset modifier. They stay
        // fixed during a gesture, even while the moved anchors reroute edges.
        struct VertexFrames<Vertex: Hashable>: PreferenceKey {
            static var defaultValue: [Vertex: CGRect] { [:] }

            static func reduce(value: inout [Vertex: CGRect], nextValue: () -> [Vertex: CGRect]) {
                value.merge(nextValue()) { _, new in new }
            }
        }

        private enum DragFramesKey: EnvironmentKey {
            static var defaultValue: Any? { nil }
        }

        extension EnvironmentValues {
            var graphDragFrames: Any? {
                get { self[DragFramesKey.self] }
                set { self[DragFramesKey.self] = newValue }
            }
        }

        @available(macOS 13, iOS 16, watchOS 9, *)
        private struct DragContext<Vertex: Hashable>: ViewModifier {
            let enabled: Bool
            @State private var frames: [Vertex: CGRect] = [:]

            func body(content: Content) -> some View {
                if enabled {
                    content
                        .environment(\.graphDragFrames, frames)
                        // Xcode 16.2 makes onPreferenceChange sendable. Observe the
                        // preference in the view so vertex keys can stay on the main actor.
                        .backgroundPreferenceValue(VertexFrames<Vertex>.self) { measured in
                            Color.clear
                                .allowsHitTesting(false)
                                .observeDiagramValue(measured) { frames = $0 }
                        }
                        .transformPreference(VertexFrames<Vertex>.self) { $0 = [:] }
                } else {
                    content
                }
            }
        }

        struct DragPreview {
            var translation: CGSize = .zero
            var guides = Path()
        }

        @available(macOS 13, iOS 16, watchOS 9, *)
        extension GraphInteraction {
            var usesSnapping: Bool {
                offsets != nil && (gridSpacing != nil || alignmentTolerance != nil)
            }

            func preview(_ vertex: Vertex, by translation: CGSize, frames: [Vertex: CGRect]) -> DragPreview {
                guard usesSnapping, let frame = frames[vertex] else { return DragPreview(translation: translation) }
                let offsets = offsets?.wrappedValue ?? [:]
                func center(_ key: Vertex, in frame: CGRect) -> CGPoint {
                    let offset = offsets[key] ?? .zero
                    return CGPoint(x: frame.midX + offset.width, y: frame.midY + offset.height)
                }
                let start = center(vertex, in: frame)
                let target = CGPoint(x: start.x + translation.width, y: start.y + translation.height)
                var column: CGPoint?
                var row: CGPoint?
                if let tolerance = alignmentTolerance {
                    for (key, other) in frames where key != vertex {
                        let point = center(key, in: other)
                        if closer(point, than: column, to: target, along: \.x, tolerance: tolerance) { column = point }
                        if closer(point, than: row, to: target, along: \.y, tolerance: tolerance) { row = point }
                    }
                }
                func grid(_ value: CGFloat) -> CGFloat {
                    guard let gridSpacing else { return value }
                    return (floor(value / gridSpacing) + 0.5) * gridSpacing
                }
                let end = CGPoint(x: column?.x ?? grid(target.x), y: row?.y ?? grid(target.y))
                var guides = Path()
                if let column {
                    guides.move(to: CGPoint(x: end.x, y: min(column.y, end.y) - 12))
                    guides.addLine(to: CGPoint(x: end.x, y: max(column.y, end.y) + 12))
                }
                if let row {
                    guides.move(to: CGPoint(x: min(row.x, end.x) - 12, y: end.y))
                    guides.addLine(to: CGPoint(x: max(row.x, end.x) + 12, y: end.y))
                }
                return DragPreview(translation: CGSize(width: end.x - start.x, height: end.y - start.y), guides: guides)
            }

            private func closer(
                _ point: CGPoint,
                than current: CGPoint?,
                to target: CGPoint,
                along axis: KeyPath<CGPoint, CGFloat>,
                tolerance: CGFloat
            ) -> Bool {
                let distance = abs(point[keyPath: axis] - target[keyPath: axis])
                guard distance <= tolerance else { return false }
                guard let current else { return true }
                let best = abs(current[keyPath: axis] - target[keyPath: axis])
                // Break ties deterministically, favoring a shorter guide.
                if distance != best { return distance < best }
                let length = hypot(point.x - target.x, point.y - target.y)
                let previous = hypot(current.x - target.x, current.y - target.y)
                return length == previous ? (point.x, point.y) < (current.x, current.y) : length < previous
            }
        }
    #endif
#endif
