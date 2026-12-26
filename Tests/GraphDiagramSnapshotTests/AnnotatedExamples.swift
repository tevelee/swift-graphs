#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var tideTimes: some View {
            Panel("Morning crossing", subtitle: "South channel · High tide at 06:40", dark: true) {
                let route = InlineGraph(edges: [("Marina", "Sandbar"), ("Sandbar", "Buoy 8"), ("Buoy 8", "Haven")])
                GraphDiagram(route, layout: .layered(spacing: 44))
                    .vertexTint { $0 == "Sandbar" ? .orange : .cyan }
                    .graphAnnotation(at: "Marina", position: .bottom) { Text("06:10") }
                    .graphAnnotation(at: "Sandbar", position: .bottom) { Text("06:35") }
                    .graphAnnotation(at: "Buoy 8", position: .bottom) { Text("06:50") }
                    .graphAnnotation(at: "Haven", position: .bottom) { Text("07:15") }
                    .graphAnnotation(at: "Sandbar", spacing: 10) {
                        Label("Shallow water", systemImage: "water.waves")
                            .font(.caption.bold()).foregroundStyle(.orange)
                    }
                    .font(.callout.monospacedDigit())
                    .padding(.vertical, 24)
            }
        }

        var captionSides: some View {
            Panel("Valley sensors", subtitle: "Air temperature at four monitoring stations") {
                let links = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (0, 4)])
                let centers = [CGPoint.zero, CGPoint(x: 0, y: -86), CGPoint(x: 110, y: 0), CGPoint(x: 0, y: 86), CGPoint(x: -110, y: 0)]
                let names = ["Base", "N", "E", "S", "W"]
                GraphDiagram(links.indexingIncomingEdges().undirected(), layout: .positioned { centers[$0] }) {
                    Text(names[$0]).fontWeight(.semibold)
                }
                .vertexTint { $0 == 1 ? .blue : .teal }
                .graphAnnotation(at: 1) { Text("Ridge · 4 °C").foregroundStyle(.blue) }
                .graphAnnotation(at: 2, position: .trailing) { Text("Pines · 8 °C") }
                .graphAnnotation(at: 3, position: .bottom) { Text("Lake · 11 °C") }
                .graphAnnotation(at: 4, position: .leading) { Text("Meadow · 9 °C") }
                .graphDiagramStyle(.network)
                .font(.callout.weight(.medium))
                .padding(.horizontal, 98).padding(.vertical, 22)
            }
        }

        var borderCrossing: some View {
            Panel("Vienna to Brno", subtitle: "The border lies between the middle two stops") {
                let route = InlineGraph(edges: [("Wien", "Hohenau"), ("Hohenau", "Břeclav"), ("Břeclav", "Brno")])
                GraphDiagram(route, layout: .layered(spacing: 58))
                    .graphBackground { proxy in
                        if let west = proxy.frame(of: "Hohenau"), let east = proxy.frame(of: "Břeclav") {
                            let border = (west.maxX + east.minX) / 2
                            let bottom = proxy.bounds.maxY + 16
                            let top = proxy.bounds.minY - 38
                            Path { path in
                                path.move(to: CGPoint(x: border, y: top))
                                path.addLine(to: CGPoint(x: border, y: bottom))
                            }
                            .stroke(.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                            Text("AUSTRIA").position(x: border / 2, y: top + 12)
                            Text("CZECHIA").position(x: (border + proxy.bounds.maxX) / 2, y: top + 12)
                        }
                    }
                    .graphCluster(["Wien", "Hohenau"]) { Capsule().fill(.red.opacity(0.08)) }
                    .graphCluster(["Břeclav", "Brno"]) { Capsule().fill(.blue.opacity(0.08)) }
                    .vertexTint { $0 == "Wien" || $0 == "Hohenau" ? .red : .blue }
                    .font(.caption.weight(.bold)).tracking(1)
                    .padding(.top, 40).padding(.bottom, 16).padding(.horizontal, 12)
            }
        }

        var modelLayers: some View {
            Panel("Risk model", subtitle: "Three signals feed two scoring rules") {
                let model = InlineGraph(edges: [(0, 3), (1, 3), (1, 4), (2, 4), (3, 5), (4, 5)])
                let labels = ["Device", "Location", "Amount", "Identity", "Spending", "Risk"]
                let layers = ["Input", "Rules", "Output"]
                let colors = [Color.blue, .indigo, .purple]
                let layer: (Int) -> Int = { $0 < 3 ? 0 : $0 < 5 ? 1 : 2 }
                GraphDiagram(model, layout: .layered(spacing: 70, siblingSpacing: 22)) { id in
                    Text(labels[id]).frame(width: 66)
                }
                .graphClusters(by: layer, padding: 14) { index in
                    Zone(title: layers[index], color: colors[index])
                }
                .vertexTint { colors[layer($0)] }
                .graphEdgeRouting(.curved)
                .padding(.top, 26).padding([.horizontal, .bottom], 14)
            }
        }

        var soundStage: some View {
            Panel("Live mix", subtitle: "Two drum microphones share a bus inside the band mix", dark: true) {
                let audio = InlineGraph(edges: [("Kick", "Drums"), ("Snare", "Drums"), ("Drums", "Mix"), ("Bass", "Mix"), ("Mix", "Main")])
                GraphDiagram(
                    audio,
                    layout: .positioned {
                        switch $0 {
                            case "Kick": .init(x: 0, y: 0)
                            case "Snare": .init(x: 0, y: 64)
                            case "Drums": .init(x: 120, y: 32)
                            case "Bass": .init(x: 120, y: 150)
                            case "Mix": .init(x: 250, y: 91)
                            default: .init(x: 390, y: 91)
                        }
                    }
                )
                .graphCluster(["Kick", "Snare", "Drums"], padding: 18) { Zone(title: "Percussion", color: .orange) }
                .graphCluster(["Kick", "Snare", "Drums", "Bass", "Mix"], padding: 46) { Zone(title: "Band", color: .mint) }
                .vertexTint { ["Kick", "Snare", "Drums"].contains($0) ? .orange : .mint }
                .graphDiagramStyle(.compact)
                .graphEdgeRouting(.curved)
                .padding(.leading, 50).padding(.top, 60).padding(.bottom, 46)
            }
        }

        var serverRooms: some View {
            Panel("Mirrored storage", subtitle: "Each site keeps an independent backup chain") {
                let nodes = InlineGraph(edges: [(0, 1), (1, 2), (3, 4), (4, 5)])
                let site = nodes.vertexMap { $0 < 3 ? "Dublin" : "Paris" }
                let location: (Int) -> String = { site[$0] }
                let devices = ["Gateway", "Storage", "Archive"]
                GraphDiagram(nodes, layout: .grid(columns: 3, spacing: 64)) { id in
                    Label(devices[id % 3], systemImage: ["network", "externaldrive", "archivebox"][id % 3])
                }
                .graphClusters(by: location, padding: 16) { name in
                    Zone(title: name, color: name == "Dublin" ? .teal : .indigo)
                }
                .vertexTint { site[$0] == "Dublin" ? .teal : .indigo }
                .padding(.top, 30).padding([.bottom, .horizontal], 16)
            }
        }

        var warehouse: some View {
            Panel("Packing line", subtitle: "Orders move from receiving to the loading bay") {
                let orders = InlineGraph(edges: [("Scan", "Sort"), ("Sort", "Box"), ("Sort", "Wrap"), ("Box", "Dispatch"), ("Wrap", "Dispatch")])
                let steps = [["Scan"], ["Sort"], ["Box", "Wrap"], ["Dispatch"]]
                let halls = ["Intake", "Routing", "Packing", "Outbound"]
                GraphDiagram(orders, layout: .layered(axis: .vertical, spacing: 44, siblingSpacing: 56))
                    .graphBackground { proxy in
                        ForEach(steps.indices, id: \.self) { index in
                            if let frame = proxy.frame(of: steps[index]) {
                                let band = CGRect(x: -120, y: frame.minY - 11, width: proxy.bounds.width + 140, height: frame.height + 22)
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(.indigo.opacity(index.isMultiple(of: 2) ? 0.1 : 0.04))
                                    .frame(width: band.width, height: band.height)
                                    .position(x: band.midX, y: band.midY)
                                Text(halls[index])
                                    .font(.callout.weight(.medium)).foregroundStyle(.indigo)
                                    .frame(width: 88, alignment: .leading)
                                    .position(x: band.minX + 60, y: band.midY)
                            }
                        }
                    }
                    .graphDiagramStyle(.flowchart)
                    .padding(.leading, 120).padding(.trailing, 20).padding(.vertical, 12)
            }
        }

        var foldedWorkflow: some View {
            Panel("Editorial desk", subtitle: "One review stage contains two independent checks") {
                VStack(spacing: 42) {
                    EditorialReview(expanded: true)
                    EditorialReview(expanded: false)
                }
            }
        }

        var bikeLoop: some View {
            Panel("Riverside loop", subtitle: "Next leg · Bridge to the orchard", dark: true) {
                let trail = InlineGraph(edges: [
                    ("Pier", "Bridge"), ("Bridge", "Orchard"), ("Orchard", "Mill"), ("Mill", "Lock"), ("Lock", "Park"), ("Park", "Pier"),
                ])
                GraphDiagram(trail, layout: .circular(spacing: 34))
                    .graphOverlay { proxy in
                        VStack(spacing: 4) {
                            Image(systemName: "bicycle").font(.title2)
                            Text("12.6 km").font(.title3.bold())
                        }
                        .foregroundStyle(.mint)
                        .position(x: proxy.bounds.midX, y: proxy.bounds.midY)
                    }
                    .graphBackground { proxy in
                        if let next = proxy.edges.first(where: { $0.source == "Bridge" }), let path = proxy.path(of: next) {
                            path.stroke(.mint.opacity(0.24), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        }
                    }
                    .edgeTint { $0.source == "Bridge" ? .mint : nil }
                    .vertexTint { $0 == "Bridge" || $0 == "Orchard" ? .mint : .gray }
                    .graphDiagramStyle(.compact)
            }
        }
    }

    @available(macOS 13, *)
    private struct Zone: View {
        let title: String
        let color: Color
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 16)
            shape.fill(color.opacity(0.08))
                .overlay { shape.strokeBorder(color.opacity(0.55), lineWidth: 1) }
                .overlay(alignment: .top) {
                    Text(title).font(.caption.weight(.bold))
                        .padding(.horizontal, 9).padding(.vertical, 3)
                        .foregroundStyle(scheme == .dark ? .black : Color.white)
                        .background(color, in: Capsule())
                        .fixedSize().offset(y: -10)
                }
        }
    }

    @available(macOS 13, *)
    private struct EditorialReview: View {
        @State var expanded: Bool
        private let workflow = InlineGraph(edges: [("Draft", "Facts"), ("Draft", "Copy"), ("Facts", "Publish"), ("Copy", "Publish")])

        var body: some View {
            let checks = ["Facts", "Copy"]
            if expanded {
                GraphDiagram(workflow, layout: .layered(spacing: 92, siblingSpacing: 18))
                    .graphCluster(checks, padding: 16) { Zone(title: "Review", color: .indigo) }
                    .onVertexTap { if checks.contains($0) { expanded = false } }
                    .padding(.top, 24).padding(.bottom, 16)
            } else {
                let partition = VertexPartition(groups: [["Draft"], checks, ["Publish"]])
                let folded = workflow.quotient(by: partition)
                GraphDiagram(folded, layout: .layered(spacing: 90)) { group in
                    if group == 1 {
                        Label("Review", systemImage: "plus.circle.fill")
                    } else {
                        Text(folded[group]?.first ?? "")
                    }
                } edge: { edge in
                    Text("\(folded[edge].count) links")
                }
                .onVertexTap { if $0 == 1 { expanded = true } }
            }
        }
    }
#endif
