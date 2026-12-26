#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var alpineTrail: some View {
            Panel("Alpine footpaths", subtitle: "Walking distances on either side of the pass", dark: true) {
                let paths = InlineGraph(edges: [("Cabin", "Pass"), ("Lake", "Pass")])
                let trails = paths.indexingIncomingEdges().undirected()
                GraphDiagram(
                    trails,
                    layout: .positioned { place in
                        switch place {
                            case "Cabin": CGPoint(x: 0, y: 146)
                            case "Pass": CGPoint(x: 204, y: 0)
                            default: CGPoint(x: 408, y: 112)
                        }
                    },
                    edge: { edge in
                        Text(trails.source(of: edge) == "Cabin" ? "3.2 km" : "2.6 km")
                            .font(.callout.weight(.medium)).monospacedDigit()
                            .padding(.horizontal, 6).padding(.vertical, 2)
                    }
                )
                .edgeLabelPosition(followsEdge: true)
                .edgeTint { _ in .mint }
                .tint(.mint)
            }
        }

        var transferWindow: some View {
            Panel("Flight connections", subtitle: "Check in at departure and collect bags on arrival") {
                let flight = InlineGraph(edges: [("Vienna", "Berlin"), ("Berlin", "Oslo")])
                GraphDiagram(
                    flight,
                    layout: .layered(spacing: 160),
                    edge: { leg in
                        Text(leg.source == "Vienna" ? "Check in" : "Baggage")
                            .font(.caption.bold()).foregroundStyle(.indigo)
                    }
                )
                .edgeLabelPosition { leg in
                    let first = leg.source == "Vienna"
                    return GraphEdgeLabelPosition(first ? 0.24 : 0.76, offset: CGSize(width: 0, height: first ? -16 : 16))
                }
                .padding(.vertical, 4)
            }
        }

        var parallelQuotes: some View {
            Panel("Courier quotes", subtitle: "Three shipping options for the same destination") {
                let quotes = KeyedGraph<String, NoValue, String> {
                    ("Shop", "Home", "Bike  ·  €6")
                    ("Shop", "Home", "Express  ·  €9")
                    ("Shop", "Home", "Saver  ·  €4")
                }
                GraphDiagram(
                    quotes,
                    layout: .layered(spacing: 196),
                    edge: { option in
                        Text(quotes[option]).font(.callout.weight(.medium)).monospacedDigit()
                            .frame(width: 104, height: 32)
                            .background(.background, in: Capsule())
                            .overlay { Capsule().strokeBorder(.indigo.opacity(0.35)) }
                    }
                )
                .edgeLabelPosition()
            }
        }

        var feedbackLoop: some View {
            Panel("Export queue", subtitle: "Retry the same job until the file is ready", dark: true) {
                let jobs = InlineGraph(edges: [("Queue", "Render"), ("Render", "Render"), ("Render", "Save")])
                GraphDiagram(
                    jobs,
                    layout: .layered(spacing: 100),
                    edge: { edge in
                        if edge.source == edge.destination {
                            Label("Retry after 30 s", systemImage: "clock.arrow.circlepath")
                                .font(.callout.weight(.semibold)).foregroundStyle(.orange)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(.orange.opacity(0.14), in: Capsule())
                        } else {
                            Text(edge.source == "Queue" ? "Start" : "Ready")
                        }
                    }
                )
                .edgeLabelPosition()
                .edgeTint { $0.source == $0.destination ? .orange : .cyan }
                .tint(.cyan)
            }
        }
    }
#endif
