#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension GalleryDiagram {
        var styleComparison: some View {
            ExampleState(Optional("Check")) { selection in
                Panel("Import contacts", subtitle: "The same workflow in four styles") {
                    let jobs = InlineGraph(edges: [("Read", "Check"), ("Check", "Save"), ("Check", "Skip")])
                    let workflow = GraphDiagram(jobs, layout: .layered(spacing: 48, siblingSpacing: 14), selection: selection)
                        .vertexTint { $0 == "Skip" ? Color(red: 0.72, green: 0.24, blue: 0.04) : nil }
                    Grid(alignment: .leading, horizontalSpacing: 32, verticalSpacing: 28) {
                        GridRow {
                            Text("Automatic")
                            workflow
                        }
                        GridRow {
                            Text("Compact")
                            workflow.graphDiagramStyle(.compact)
                        }
                        GridRow {
                            Text("Flowchart")
                            workflow.graphDiagramStyle(.flowchart)
                        }
                        GridRow {
                            Text("Plain")
                            workflow.graphDiagramStyle(.plain)
                        }
                    }
                }
            }
        }

        var network: some View {
            ExampleState(Optional("BER")) { selection in
                Panel("Regional backbone", subtitle: "Six exchanges · Berlin selected", dark: true) {
                    let fibers = InlineGraph(edges: [
                        ("AMS", "HAM"), ("HAM", "BER"), ("BER", "PRG"), ("PRG", "VIE"),
                        ("VIE", "FRA"), ("FRA", "AMS"), ("AMS", "BER"), ("BER", "FRA"),
                    ])
                    GraphDiagram(fibers.indexingIncomingEdges().undirected(), layout: .circular(spacing: 32), selection: selection)
                        .graphDiagramStyle(.network)
                        .tint(.cyan)
                }
            }
        }

        var dispatch: some View {
            Panel("Warehouse dispatch", subtitle: "Orders split by delivery method") {
                let tasks = InlineGraph(edges: [("Pack", "Locker"), ("Pack", "Courier"), ("Pack", "Pickup"), ("Courier", "Track")])
                GraphDiagram(tasks, layout: .layered(axis: .vertical, spacing: 40))
                    .vertexTint { $0 == "Locker" ? .orange : .teal }
                    .graphDiagramStyle(.flowchart)
            }
        }

        var services: some View {
            Panel("Service health", subtitle: "Search is responding slowly", dark: true) {
                let calls = InlineGraph(edges: [("Web", "API"), ("API", "Cache"), ("API", "Search"), ("API", "Storage")])
                GraphDiagram(calls, layout: .layered(spacing: 54)) { service in
                    HStack(spacing: 6) {
                        Image(systemName: service == "Search" ? "clock" : "checkmark.circle")
                        Text(service)
                    }
                }
                .vertexTint { $0 == "Search" ? .orange : .mint }
                .edgeTint { $0.destination == "Search" ? .orange : nil }
                .graphDiagramStyle(.compact)
                .graphEdgeRouting(.curved)
            }
        }

        var tournament: some View {
            Panel("Semifinals", subtitle: "Four clubs competing for two places") {
                let games = InlineGraph(edges: [("Port", "Port · 2"), ("City", "Port · 2"), ("Vale", "Vale · 3"), ("Rovers", "Vale · 3")])
                GraphDiagram(games, layout: .layered(spacing: 84)) { team in
                    Text(team).bold().frame(width: 86, alignment: .leading).padding(6)
                        .background(.white, in: RoundedRectangle(cornerRadius: 4))
                }
                .graphDiagramStyle(.plain)
                .graphEdgeRouting(.orthogonal)
            }
        }
    }
#endif
