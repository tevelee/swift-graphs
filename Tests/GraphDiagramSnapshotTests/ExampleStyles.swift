#if os(macOS)
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    struct BuildStyle: GraphDiagramStyle {
        @Environment(\.colorScheme) private var scheme

        func makeVertex(configuration: VertexConfiguration) -> some View {
            let color = scheme == .dark ? Color.cyan : .indigo
            return configuration.label
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(configuration.isSelected ? color.opacity(0.2) : Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(configuration.isSelected ? color : .clear) }
        }

        func makeEdge(configuration: EdgeConfiguration) -> some View {
            let color = configuration.isIncidentToSelection ? (scheme == .dark ? Color.cyan : .indigo) : Color.secondary
            ZStack {
                configuration.path.stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                configuration.arrowhead?.fill(color)
                configuration.label.position(configuration.midpoint)
            }
        }
    }

    @available(macOS 13, *)
    struct ReportingStyle: GraphDiagramStyle {
        func makeEdge(configuration: EdgeConfiguration) -> some View {
            let start = configuration.source
            let end = configuration.destination
            let middle = (start.maxY + end.minY) / 2
            Path { path in
                path.move(to: CGPoint(x: start.midX, y: start.maxY))
                path.addLine(to: CGPoint(x: start.midX, y: middle))
                path.addLine(to: CGPoint(x: end.midX, y: middle))
                path.addLine(to: CGPoint(x: end.midX, y: end.minY))
            }
            .stroke(Color.indigo.opacity(0.6), lineWidth: 1.5)
        }
    }

    @available(macOS 13, *)
    struct TramStyle: GraphDiagramStyle {
        func makeVertex(configuration: VertexConfiguration) -> some View {
            let width: CGFloat = configuration.isSelected ? 24 : 16
            Circle()
                .fill(.white)
                .frame(width: width, height: width)
                .overlay { Circle().strokeBorder(Color.indigo, lineWidth: 4) }
                .overlay { configuration.label.fixedSize() }
        }

        func makeEdge(configuration: EdgeConfiguration) -> some View {
            Path { path in
                path.move(to: CGPoint(x: configuration.source.midX, y: configuration.source.midY))
                path.addLine(to: CGPoint(x: configuration.destination.midX, y: configuration.destination.midY))
            }
            .stroke(Color.indigo, lineWidth: 7)
        }
    }
#endif
