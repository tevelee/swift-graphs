#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var trainLine: some View {
            Panel("Airport express", subtitle: "Trains run in both directions") {
                let rail = InlineGraph(edges: [("Union", "Central"), ("Park", "Central"), ("Park", "Airport")])
                GraphDiagram(rail.indexingIncomingEdges().undirected(), selection: .constant("Park"))
                    .graphDiagramStyle(.compact)
                    .tint(.teal)
            }
        }

        var fulfillment: some View {
            Panel("Order tracking", subtitle: "Arabic · Shipped") {
                let order = InlineGraph(edges: [("استلام الطلب", "تجهيز"), ("تجهيز", "شحن"), ("شحن", "تسليم")])
                GraphDiagram(
                    order,
                    selection: .constant("شحن"),
                    edge: { edge in
                        if edge.destination == "شحن" { Text("يومان") }
                    }
                )
                .graphDiagramStyle(.flowchart)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
            }
        }

        var hub: some View {
            Panel("Home network", subtitle: "Six devices connected to the router", dark: true) {
                let devices = ["TV", "Speaker", "Laptop", "Tablet", "Camera", "Printer"]
                let wifi = InlineGraph(edges: devices.map { ("Router", $0) })
                GraphDiagram(wifi.indexingIncomingEdges().undirected(), selection: .constant("Router"))
                    .tint(.orange)
            }
        }

        var rotation: some View {
            Panel("Equipment checks", subtitle: "Repeat after every maintenance cycle") {
                GraphDiagram(InlineGraph(edges: [("Inspect", "Clean"), ("Clean", "Test"), ("Test", "Log"), ("Log", "Inspect")]))
                    .tint(.teal)
            }
        }

        var library: some View {
            Panel("Course catalog", subtitle: "No prerequisites") {
                let courses = InlineGraph<String, SimpleEdge<String>>(
                    vertices: ["Drawing", "Weaving", "Clay", "Woodwork", "Printing", "Sculpture", "Metalwork", "Textiles", "Painting"],
                    edges: []
                )
                GraphDiagram(courses, selection: .constant("Clay")).graphDiagramStyle(.compact).tint(.purple)
            }
        }

        var customLayout: some View {
            Panel("Overnight backup", subtitle: "Jobs start after the previous task finishes", dark: true) {
                let jobs = InlineGraph(edges: [("Extract", "Compress"), ("Compress", "Upload"), ("Upload", "Verify")])
                let steps = GraphDiagramLayout<String>.custom { vertices, _ in
                    var cursor = CGPoint.zero
                    return vertices.map { item in
                        defer {
                            cursor.x += item.size.width + 20
                            cursor.y += item.size.height + 8
                        }
                        return CGPoint(x: cursor.x + item.size.width / 2, y: cursor.y)
                    }
                }
                GraphDiagram(jobs, layout: steps, selection: .constant("Upload"))
                    .graphEdgeRouting(.curved).tint(.cyan)
            }
        }

        var floorPlan: some View {
            Panel("Gallery walk", subtitle: "Follow the numbered rooms from the foyer") {
                let rooms = InlineGraph(vertices: 1 ... 9, edges: [(1, 2), (2, 3), (3, 6), (6, 5), (5, 4), (4, 7), (7, 8), (8, 9)])
                GraphDiagram(rooms, layout: .grid(columns: 3, spacing: 34), selection: .constant(5)) { room in
                    Text(room == 1 ? "Foyer" : "Room \(room)").frame(width: 64)
                }
                .graphDiagramStyle(.flowchart).tint(.brown)
            }
        }
    }
#endif
