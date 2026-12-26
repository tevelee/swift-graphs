#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var baggageBelts: some View {
            Panel("Baggage reclaim", subtitle: "Four arrivals share two belts") {
                let arrivals = InlineGraph(edges: [("Lisbon", "Belt 4"), ("Vienna", "Belt 8"), ("Porto", "Belt 4"), ("Prague", "Belt 8")])
                HStack(spacing: 28) {
                    ForEach([1, 4], id: \.self) { passes in
                        VStack(spacing: 14) {
                            Text(passes == 1 ? "One sweep" : "Both directions").font(.caption.bold())
                            GraphDiagram(arrivals, layout: .layered(spacing: 76, siblingSpacing: 12).minimizeCrossings(passes: passes))
                                .edgeTint { $0.destination == "Belt 4" ? .indigo : .orange }
                                .graphVertexStyle(.capsule)
                                .graphEdgeStyle(.curvedArrow)
                        }
                    }
                }
            }
        }

        var buildAgents: some View {
            Panel("Release builders", subtitle: "Jobs grouped by build host and signing key", dark: true) {
                let graph = InlineGraph(edges: [
                    ("Phone", "Mac A"), ("Desktop", "Mac B"), ("Watch", "Mac A"), ("Tablet", "Mac B"),
                    ("Mac A", "Mobile key"), ("Mac B", "Desktop key"),
                ])
                GraphDiagram(graph, layout: .layered(axis: .vertical).minimizeCrossings().spacing(horizontal: 20, vertical: 46))
                    .vertexTint { $0.hasSuffix("key") ? .mint : .cyan }
                    .graphEdgeStyle(.curvedArrow)
            }
        }
    }
#endif
