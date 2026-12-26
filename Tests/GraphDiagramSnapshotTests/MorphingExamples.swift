#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var handoffRoutes: some View {
            Panel("Shift handoff", subtitle: "Switching from the floor plan to the process view") {
                let handoff = InlineGraph(edges: [("Intake", "Dispatch"), ("Intake", "Triage")])
                HStack(spacing: 24) {
                    ForEach([0, 50, 100], id: \.self) { percent in
                        VStack(spacing: 16) {
                            Text(["Direct", "Halfway", "Right angles"][percent / 50]).font(.caption.bold())
                            GraphDiagram(handoff, layout: .layered(axis: .vertical, spacing: 100, siblingSpacing: 22))
                                .edgeTint { $0.destination == "Dispatch" ? .indigo : .orange }
                                .graphVertexStyle(.capsule)
                                .graphEdgeRouting(from: .direct, to: .orthogonal, progress: CGFloat(percent) / 100)
                        }
                    }
                }
            }
        }

        var busDiversion: some View {
            Panel("Night service", subtitle: "Following the same transfer as the map straightens", dark: true) {
                let route = InlineGraph(edges: [("Depot", "Museum"), ("Museum", "Station")])
                VStack(spacing: 20) {
                    ForEach([0, 50, 100], id: \.self) { percent in
                        HStack(spacing: 20) {
                            Text("\(percent)%").font(.caption.monospaced()).frame(width: 38, alignment: .trailing)
                            GraphDiagram(
                                route,
                                layout: .positioned { place in
                                    switch place {
                                        case "Depot": CGPoint(x: 0, y: 56)
                                        case "Museum": CGPoint(x: 192, y: 0)
                                        default: CGPoint(x: 384, y: 56)
                                    }
                                },
                                edge: { Text($0.source == "Depot" ? "6 min" : "9 min") }
                            )
                            .edgeTint { _ in .mint }
                            .graphVertexStyle(.capsule)
                            .graphEdgeRouting(from: .orthogonal, to: .curved, progress: CGFloat(percent) / 100)
                            .tint(.mint)
                        }
                    }
                }
            }
        }
    }
#endif
