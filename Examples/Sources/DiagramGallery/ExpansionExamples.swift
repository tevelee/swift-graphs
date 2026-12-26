#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension GalleryDiagram {
        var freightHubs: some View {
            ExampleState(Set(["Rail"])) { expanded in
                Panel(
                    "Freight transfer",
                    subtitle: expanded.wrappedValue == ["Rail"] ? "Rail terminals expanded between two ports" : "Tap a port or yard to change its group"
                ) {
                    let route = InlineGraph(edges: [
                        ("Quay", "Customs"), ("Customs", "West yard"), ("West yard", "East yard"),
                        ("East yard", "Depot"), ("Depot", "Pier"),
                    ])
                    let region: (String) -> String = { stop in
                        switch stop {
                            case "Quay", "Customs": "North port"
                            case "Depot", "Pier": "South port"
                            default: "Rail"
                        }
                    }
                    GraphDiagram(route, groupedBy: region, expanded: expanded)
                        .vertexTint { $0.group == "Rail" ? .orange : .indigo }
                        .graphClusters(by: \.group) { group in
                            if group == "Rail" {
                                RoundedRectangle(cornerRadius: 16).fill(.orange.opacity(0.1))
                            }
                        }
                        .padding(.vertical, 12)
                }
            }
        }

        var apiRegions: some View {
            ExampleState(Set(["Clients", "Storage"])) { expanded in
                Panel(
                    "Request latency",
                    subtitle: expanded.wrappedValue == ["Clients", "Storage"]
                        ? "Clients and storage expanded · Gateway collapsed" : "Tap a service or group to change its detail",
                    dark: true
                ) {
                    let calls = KeyedGraph<String, NoValue, Int> {
                        ("Web", "Auth", 11)
                        ("Mobile", "Auth", 28)
                        ("Auth", "Router", 3)
                        ("Router", "Cache", 2)
                        ("Router", "Database", 15)
                    }
                    let tier: (String) -> String = { service in
                        switch service {
                            case "Web", "Mobile": "Clients"
                            case "Cache", "Database": "Storage"
                            default: "Gateway"
                        }
                    }
                    GraphDiagram(
                        calls,
                        groupedBy: tier,
                        expanded: expanded,
                        layout: .clustered(by: \.group, outer: .layered(spacing: 128)) { _ in .grid(columns: 1, spacing: 64) }
                    ) { service in
                        Text(service).font(.body.monospaced())
                    } summary: { name, members in
                        VStack(spacing: 4) {
                            Label(name, systemImage: "plus.circle.fill").bold()
                            Text("\(members.count) services").font(.caption)
                        }
                    } edge: { call in
                        Text("\(calls[call]) ms").monospacedDigit()
                    }
                    .vertexTint { $0.group == "Gateway" ? .orange : .cyan }
                    .edgeTint { calls[$0] > 20 ? .orange : nil }
                    .graphClusters(by: \.group, padding: 16) { group in
                        if group != "Gateway" {
                            RoundedRectangle(cornerRadius: 18).fill(.cyan.opacity(0.08))
                        }
                    }
                    .padding(16)
                }
            }
        }

        var campusNetwork: some View {
            Panel("Campus fiber", subtitle: "The two links stay separate when a building closes") {
                VStack(spacing: 38) {
                    CampusLinks(expanded: [])
                    CampusLinks(expanded: ["Library"])
                }
            }
        }
    }

    @available(macOS 13, *)
    private struct CampusLinks: View {
        @State var expanded: Set<String>

        var body: some View {
            let links = InlineGraph(edges: [("Lab A", "East"), ("Lab B", "West")])
            let fiber = links.indexingIncomingEdges().undirected()
            let building: (String) -> String = { $0.hasPrefix("Lab") ? "Science" : "Library" }
            GraphDiagram(
                fiber,
                groupedBy: building,
                expanded: $expanded,
                layout: .clustered(by: \.group, outer: .layered(spacing: 136)) { _ in .grid(columns: 1, spacing: 20) }
            ) { switchName in
                Label(switchName, systemImage: "network")
            } summary: { name, _ in
                Label(name, systemImage: "plus.circle.fill")
            }
            .vertexTint { $0.group == "Library" ? .teal : .purple }
            .graphClusters(by: \.group) { name in
                if expanded.contains(name) {
                    RoundedRectangle(cornerRadius: 12).fill(.teal.opacity(0.09))
                }
            }
            .graphDiagramStyle(.compact)
            .padding(12)
        }
    }
#endif
