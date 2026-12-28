#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    extension UnitPoint {
        fileprivate static let monitor = UnitPoint(x: 1, y: 0.25)
        fileprivate static let mainMix = UnitPoint(x: 1, y: 0.75)
    }

    @available(macOS 13, *)
    extension GalleryDiagram {
        var mixingConsole: some View {
            Panel("Monitor mix", subtitle: "Route the cue signal separately from the master", dark: true) {
                let feeds = InlineGraph(edges: [("Desk", "Headphones"), ("Desk", "Speakers")])
                GraphDiagram(feeds, layout: .layered(spacing: 112, siblingSpacing: 42).connections(from: .trailing, to: .leading)) { device in
                    if device == "Desk" {
                        VStack(alignment: .trailing, spacing: 0) {
                            socket("Cue", .mint)
                            socket("Master", .orange)
                        }
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    } else {
                        Label(device, systemImage: device == "Headphones" ? "headphones" : "hifispeaker.2.fill")
                            .frame(width: 128, height: 36)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .edgePorts { edge in GraphEdgePorts(from: edge.destination == "Headphones" ? .monitor : .mainMix, to: .leading) }
                .edgeTint { $0.destination == "Headphones" ? .mint : .orange }
                .graphBackground { _ in GraphGrid(.dots) }
                .graphDiagramStyle(.plain)
                .graphEdgeStyle(.curvedArrow)
                .graphArrowhead(.open, size: 10, inset: 5)
            }
        }

        private func socket(_ caption: String, _ ink: Color) -> some View {
            Text(caption).font(.body.bold()).foregroundStyle(ink)
                .padding(.trailing, 16)
                .frame(width: 100, height: 32, alignment: .trailing)
                .overlay(alignment: .trailing) { Circle().fill(ink).frame(width: 9, height: 9).offset(x: 4.5) }
        }

        var trailPlan: some View {
            Panel("Canyon circuit", subtitle: "Counterclockwise from the visitor center") {
                let loop = InlineGraph(edges: [
                    ("Center", "Falls"), ("Falls", "Lookout"), ("Lookout", "Bridge"), ("Bridge", "Creek"), ("Creek", "Center"),
                ])
                GraphDiagram(loop, layout: .circular().startAngle(.degrees(0)).clockwise(false).radius(122))
                    .vertexTint { $0 == "Center" ? .orange : .teal }
                    .edgeTint { _ in .teal }
                    .graphOverlay { proxy in
                        VStack {
                            Image(systemName: "mountain.2.fill").font(.title2).foregroundStyle(.teal)
                            Text("7.5 km").font(.headline)
                        }
                        .position(x: proxy.bounds.midX, y: proxy.bounds.midY)
                    }
                    .graphArrowhead(.chevron, size: 13, inset: 4)
            }
        }

        var arrowLegend: some View {
            Panel("Data catalog", subtitle: "Relationship key for a reporting pipeline") {
                VStack(alignment: .leading, spacing: 12) {
                    relationship("Feeds", "Stream", "Report", .filled)
                    relationship("Inherits from", "Bar chart", "Chart", .hollowTriangle)
                    relationship("References", "Invoice", "Account", .open)
                    relationship("Forwards", "Webhook", "Queue", .chevron)
                    relationship("Part of", "Column", "Table", .diamond)
                    relationship("Grouped in", "Report", "Collection", .hollowDiamond)
                    relationship("Published at", "Dataset", "Endpoint", .circle)
                    relationship("Provides", "Service", "Query API", .hollowCircle)
                    relationship("Requires", "Dashboard", "Query API", .halfCircle)
                    relationship("Related to", "Chart", "Metric", .none)
                }
            }
        }

        private func relationship(_ title: String, _ source: String, _ destination: String, _ tip: GraphArrowhead) -> some View {
            HStack(spacing: 24) {
                Text(title).font(.caption.weight(.medium)).frame(width: 86, alignment: .leading)
                GraphDiagram(InlineGraph(edges: [(source, destination)]), layout: .layered().connections(from: .trailing, to: .leading)) {
                    Text($0).frame(width: 84)
                }
                .edgeTint { _ in .indigo }
                .graphVertexStyle(.capsule)
                .graphArrowhead(tip, size: 11, inset: 4)
            }
        }
    }
#endif
