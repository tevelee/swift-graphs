#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var nightBus: some View {
            Panel("Night shuttle", subtitle: "Proposed route after midnight", dark: true) {
                let route = InlineGraph(edges: [("Depot", "Museum"), ("Museum", "Quay"), ("Quay", "Station")])
                GraphDiagram(route, layout: .layered().reversed().spacing(horizontal: 56, vertical: 18))
                    .vertexTint { $0 == "Station" ? .orange : .mint }
                    .edgeTint { _ in .mint }
                    .graphVertexStyle(.capsule)
                    .graphEdgeStyle(.dashed)
            }
        }

        var accessTree: some View {
            Panel("Door controllers", subtitle: "The west wing is running on backup power") {
                let circuit = InlineGraph(edges: [("West", "W2"), ("East", "E2"), ("East", "E1"), ("West", "W1")])
                GraphDiagram(circuit, layout: .layered(axis: .vertical).minimizeCrossings().spacing(horizontal: 32, vertical: 52))
                    .vertexTint { $0.hasPrefix("W") ? .orange : .teal }
                    .edgeTint { $0.source == "West" ? .orange : .teal }
                    .graphVertexStyle(.circle)
                    .graphEdgeStyle(.curvedArrow)
            }
        }
    }
#endif
