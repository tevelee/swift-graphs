#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var expressRoute: some View {
            Panel("Airport express", subtitle: "Booked route · 21 minutes including the shuttle", dark: true) {
                let trip = WeightedGraph<String, UInt> {
                    ("Central", "Airport", 28)
                    ("Central", "Airport", 16)
                    ("Airport", "Terminal", 5)
                }
                let booked = GraphPath(from: "Central", edges: trip.edges().filter { trip[$0] <= 16 }, in: trip)
                GraphDiagram(trip, layout: .layered(spacing: 134), edge: { Text("\(trip[$0]) min").monospacedDigit() })
                    .highlight(booked, tint: .mint)
                    .dimUnhighlighted(0.45)
            }
        }

        var maintenanceWindow: some View {
            Panel("Database maintenance", subtitle: "Two connections to the primary replica are paused") {
                let links = InlineGraph(edges: [("API", "Primary"), ("API", "Standby"), ("Primary", "Storage"), ("Standby", "Storage")])
                let paused = links.edges().filter { $0.source == "Primary" || $0.destination == "Primary" }
                GraphDiagram(links, layout: .layered(spacing: 90, siblingSpacing: 42))
                    .highlight(vertices: ["Primary"], tint: .orange)
                    .highlight(edges: paused, tint: .orange)
                    .graphAnnotation(at: "Primary") {
                        Label("Paused", systemImage: "pause.circle.fill").font(.caption.bold()).foregroundStyle(.orange)
                    }
                    .graphEdgeRouting(.curved)
                    .padding(.top, 24)
            }
        }

        var relayIslands: some View {
            Panel("Radio relays", subtitle: "Two independent networks after the ridge link failed", dark: true) {
                let radios = InlineGraph(edges: [("Bay", "Cove"), ("Cove", "Pier"), ("Peak", "Pass"), ("Pass", "Lake")])
                let sites = VertexPartition(groups: [["Bay", "Cove", "Pier"], ["Peak", "Pass", "Lake"]])
                let colors = [Color.cyan, .orange]
                GraphDiagram(radios.indexingIncomingEdges().undirected(), layout: .grid(columns: 3, spacing: 52))
                    .colorByComponent(sites, palette: colors)
                    .graphClusters(by: sites, padding: 14) { index in
                        Capsule().fill(colors[index].opacity(0.08))
                    }
                    .graphDiagramStyle(.network)
                    .padding(14)
            }
        }

        var importCycles: some View {
            Panel("Import cycles", subtitle: "Two dependency cycles share one directional link") {
                let imports = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3)])
                let modules = ["Player", "Queue", "Track", "Model", "Cache", "Store"]
                let centers = [
                    CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 138), CGPoint(x: 116, y: 69),
                    CGPoint(x: 266, y: 69), CGPoint(x: 382, y: 0), CGPoint(x: 382, y: 138),
                ]
                let cycles = VertexPartition(groups: [[0, 1, 2], [3, 4, 5]])
                GraphDiagram(imports, layout: .positioned { centers[$0] }) {
                    Text(modules[$0]).font(.callout.monospaced())
                }
                .colorByComponent(cycles)
                .graphClusters(by: cycles, padding: 18) { _ in
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
                }
                .padding(18)
            }
        }

        var coldChain: some View {
            Panel("Cold storage", subtitle: "Temperatures above 5 °C appear in orange") {
                let chain = InlineGraph(edges: [(0, 1), (1, 2), (3, 4), (4, 5)])
                let batch = chain.vertexMap { $0 < 3 ? "Batch A" : "Batch B" }
                let readings = [3, 4, 4, 4, 8, 6]
                let temperature = chain.vertexMap { readings[$0] }
                let colors = temperature.mapValues { $0 > 5 ? Color.orange : .teal }
                let transport = chain.edgeMap { temperature[$0.destination] > 5 ? Color.orange : .teal }
                GraphDiagram(chain, layout: .grid(columns: 3, spacing: 54)) { id in
                    VStack(spacing: 3) {
                        Text(["Chiller", "Truck", "Depot"][id % 3]).font(.caption)
                        Text("\(temperature[id]) °C").font(.title3.bold()).foregroundStyle(colors[id])
                    }
                    .frame(width: 66)
                }
                .vertexTint(colors)
                .edgeTint(transport)
                .graphClusters(by: batch, padding: 14) { name in
                    RoundedRectangle(cornerRadius: 14)
                        .fill(.gray.opacity(0.08))
                        .overlay(alignment: .leading) {
                            Text(name).font(.callout.weight(.medium)).fixedSize().offset(x: -68)
                        }
                }
                .padding(.leading, 86).padding([.vertical, .trailing], 14)
            }
        }

        var evacuation: some View {
            Panel("Theater exits", subtitle: "The balcony and stalls share the final corridor", dark: true) {
                let halls = InlineGraph(edges: [
                    ("Balcony", "Stairs"), ("Stairs", "Foyer"), ("Stalls", "Aisle"), ("Aisle", "Foyer"), ("Foyer", "Plaza"),
                ])
                let balcony = halls.shortestPath(from: "Balcony", to: "Plaza")
                let stalls = halls.shortestPath(from: "Stalls", to: "Plaza")
                let common = halls.edges().filter { $0.source == "Foyer" }
                GraphDiagram(halls, layout: .layered(spacing: 56, siblingSpacing: 38))
                    .highlight(balcony, tint: .cyan)
                    .highlight(stalls, tint: .orange)
                    .highlight(vertices: ["Foyer", "Plaza"], tint: .mint)
                    .highlight(edges: common, tint: .mint)
                    .graphDiagramStyle(.flowchart)
            }
        }
    }
#endif
