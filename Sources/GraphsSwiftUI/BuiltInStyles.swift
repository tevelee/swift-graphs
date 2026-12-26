#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramVertexConfiguration {
        /// The vertex-specific color, falling back to the SwiftUI tint.
        public var resolvedTint: AnyShapeStyle { tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tint) }
    }

    /// Small capsules for a pipeline or a compact status display.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct CompactGraphDiagramStyle: GraphDiagramStyle {
        @Environment(\.colorScheme) private var scheme

        /// Creates the compact appearance.
        public init() {}

        public var vertexShape: Capsule { Capsule() }

        public func makeVertex(configuration: VertexConfiguration) -> some View {
            let ink = configuration.resolvedTint
            configuration.label
                .font(.caption.weight(.semibold))
                .foregroundStyle(scheme == .dark ? ink : AnyShapeStyle(.primary))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(ink.opacity(configuration.isSelected ? 0.24 : 0.11), in: vertexShape)
                .overlay {
                    if configuration.isSelected { vertexShape.strokeBorder(ink, lineWidth: 1.5) }
                }
        }
    }

    /// Circular vertices sized to enclose each label, useful for small networks.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct NetworkGraphDiagramStyle: GraphDiagramStyle {
        /// Creates the network appearance.
        public init() {}

        public var vertexShape: Circle { Circle() }

        public func makeVertex(configuration: VertexConfiguration) -> some View {
            let ink = configuration.resolvedTint
            CircleLabel {
                configuration.label.font(.callout.weight(.semibold))
            }
            .background(.background, in: vertexShape)
            .background {
                if configuration.isSelected { Circle().fill(ink.opacity(0.18)).padding(-5) }
            }
            .overlay {
                Circle().fill(ink.opacity(configuration.isSelected ? 0.18 : 0.06))
                Circle().strokeBorder(ink.opacity(configuration.isSelected ? 1 : 0.6), lineWidth: configuration.isSelected ? 2.5 : 1.5)
            }
        }

        private struct CircleLabel: Layout {
            func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
                let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
                let side = (sizes.map { hypot($0.width, $0.height) }.max() ?? 0) + 12
                return CGSize(width: side, height: side)
            }

            func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
                for subview in subviews {
                    subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
                }
            }
        }
    }

    /// Leaves the vertex label in charge of its own background and padding.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct PlainGraphDiagramStyle: GraphDiagramStyle {
        /// Creates the plain appearance.
        public init() {}

        public func makeVertex(configuration: VertexConfiguration) -> some View {
            Group {
                if let tint = configuration.tint {
                    configuration.label.foregroundStyle(tint)
                } else {
                    configuration.label
                }
            }
            .overlay(alignment: .bottom) {
                if configuration.isSelected { Capsule().fill(configuration.resolvedTint).frame(height: 2).offset(y: 2) }
            }
        }
    }

    /// Cards with a tinted leading edge and right-angle connections between steps.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct FlowchartGraphDiagramStyle: GraphDiagramStyle {
        /// Creates the flowchart appearance.
        public init() {}

        public var edgeRouting: GraphEdgeRouting { .orthogonal }
        public var vertexShape: RoundedRectangle { RoundedRectangle(cornerRadius: 6) }

        public func makeVertex(configuration: VertexConfiguration) -> some View {
            let ink = configuration.resolvedTint
            configuration.label
                .font(.body.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(ink.opacity(configuration.isSelected ? 0.16 : 0.04))
                .background(.background)
                .overlay(alignment: .leading) { Rectangle().fill(ink).frame(width: 4) }
                .clipShape(vertexShape)
                .overlay { vertexShape.strokeBorder(ink.opacity(configuration.isSelected ? 1 : 0.35), lineWidth: configuration.isSelected ? 2 : 1) }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == CompactGraphDiagramStyle {
        /// Small tinted capsules.
        public static var compact: Self { .init() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == NetworkGraphDiagramStyle {
        /// Circles that fit their labels.
        public static var network: Self { .init() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == PlainGraphDiagramStyle {
        /// Labels without added padding or backgrounds.
        public static var plain: Self { .init() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == FlowchartGraphDiagramStyle {
        /// Workflow cards with right-angle connections.
        public static var flowchart: Self { .init() }
    }
#endif
