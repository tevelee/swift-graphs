#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var crossingRoutes: some View {
            Panel("Harbor crossings", subtitle: "Two direct ferries cross without a transfer") {
                let routes = InlineGraph(edges: [("Dock", "Pier"), ("Island", "Marina")])
                let ports = [
                    "Dock": CGPoint(x: -186, y: 0), "Pier": CGPoint(x: 186, y: 0),
                    "Island": CGPoint(x: 0, y: -108), "Marina": CGPoint(x: 0, y: 108),
                ]
                GraphDiagram(
                    routes,
                    layout: .positioned { ports[$0, default: .zero] },
                    edge: { edge in
                        Text(edge.source == "Dock" ? "14 min" : "9 min")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(edge.source == "Dock" ? Color.indigo : .teal)
                    }
                )
                .edgeLabelPosition()
                .vertexTint { $0 == "Dock" || $0 == "Pier" ? .indigo : .teal }
                .edgeTint { $0.source == "Dock" ? .indigo : .teal }
            }
        }

        var platformNotice: some View {
            Panel("Platform change", subtitle: "The service now leaves from platform 6", dark: true) {
                let route = InlineGraph(edges: [("North", "Market"), ("Market", "Civic")])
                GraphDiagram(
                    route,
                    layout: .layered(spacing: 140),
                    edge: { trip in
                        Text(trip.source == "North" ? "5 min" : "12 min")
                            .font(.callout.monospacedDigit())
                    }
                )
                .graphAnnotation(at: "Market", position: .trailing, spacing: 10) {
                    Label("Platform 6", systemImage: "tram.fill")
                        .font(.caption.bold()).foregroundStyle(.black)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.orange, in: Capsule())
                }
                .edgeLabelPosition()
                .edgeTint { _ in .cyan }
                .tint(.cyan)
            }
        }

        var dispatchWindow: some View {
            Panel("Overnight dispatch", subtitle: "Collection closes at 18:00 local time") {
                let parcels = InlineGraph(edges: [("Depot", "Airport")])
                GraphDiagram(
                    parcels,
                    layout: .layered(spacing: 296),
                    edge: { _ in Text("45 min").font(.callout.bold()).foregroundStyle(.indigo) }
                )
                .edgeLabelObstacles { proxy in [dispatchMarker(in: proxy.bounds)] }
                .graphOverlay { proxy in
                    let marker = dispatchMarker(in: proxy.bounds)
                    VStack(spacing: 5) {
                        Text("18:00").font(.callout.bold().monospacedDigit())
                        Rectangle().frame(width: 2)
                    }
                    .foregroundStyle(.orange)
                    .frame(width: marker.width, height: marker.height)
                    .position(x: marker.midX, y: marker.midY)
                }
                .edgeLabelPosition()
                .padding(.vertical, 40)
            }
        }
    }

    private func dispatchMarker(in bounds: CGRect) -> CGRect {
        CGRect(x: bounds.midX - 24, y: bounds.midY - 52, width: 48, height: 104)
    }
#endif
