#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension GalleryDiagram {
        var rowAlignment: some View {
            ExampleState(Optional("Review")) { selection in
                Panel("Photo review", subtitle: "One workflow with three row alignments") {
                    let jobs = InlineGraph(edges: [("Review", "Edit"), ("Review", "Publish")])
                    let base = GraphDiagramLayout<String>.layered(axis: .vertical)
                        .spacing(46).siblingSpacing(14).edgeRouting(.curved)
                    let alignments: [(String, UnitPoint)] = [("Leading", .leading), ("Center", .center), ("Trailing", .trailing)]
                    HStack(spacing: 32) {
                        ForEach(alignments, id: \.0) { name, anchor in
                            VStack(spacing: 20) {
                                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                                GraphDiagram(
                                    jobs,
                                    layout: base.alignment(anchor),
                                    selection: selection
                                )
                            }
                        }
                    }
                    .graphDiagramStyle(.compact)
                }
            }
        }

        var spacingComparison: some View {
            Panel("Document intake", subtitle: "Same steps with two spacing settings") {
                let jobs = InlineGraph(edges: [("Scan", "Archive"), ("Scan", "Review"), ("Review", "Sign")])
                let base = GraphDiagramLayout<String>.layered().alignment(.bottom).edgeRouting(.orthogonal)
                VStack(alignment: .leading, spacing: 22) {
                    Text("Compact").font(.headline)
                    GraphDiagram(jobs, layout: base.spacing(28).siblingSpacing(6))
                    Divider()
                    Text("Room for labels").font(.headline)
                    GraphDiagram(
                        jobs,
                        layout: base.spacing(100).siblingSpacing(32),
                        edge: { edge in
                            Text(edge.destination == "Sign" ? "approved" : edge.destination == "Archive" ? "copy" : "original")
                        }
                    )
                    .graphEdgeRouting(.curved)
                }
                .graphDiagramStyle(.compact)
                .tint(.teal)
            }
        }

        var triage: some View {
            ExampleState(Optional("Outage")) { selection in
                Panel("Support queue", subtitle: "Highest priority first", dark: true) {
                    let tickets = InlineGraph(edges: [
                        ("New ticket", "Request"), ("New ticket", "Outage"), ("New ticket", "Bug"), ("Outage", "Page on-call"),
                    ])
                    let priority = ["Outage": 1, "Bug": 2, "Request": 3]
                    let layout = GraphDiagramLayout<String>.automatic.alignment(.top)
                        .ordered { priority[$0, default: 4] < priority[$1, default: 4] }
                        .spacing(54).siblingSpacing(16).edgeRouting(.curved)
                    GraphDiagram(tickets, layout: layout, selection: selection) { ticket in
                        HStack {
                            if let rank = priority[ticket] {
                                Text("P\(rank)").font(.caption.monospaced().bold()).foregroundStyle(rank == 1 ? Color.orange : .secondary)
                            }
                            Text(ticket)
                        }
                    }
                    .graphDiagramStyle(.flowchart).tint(.orange)
                }
            }
        }

        var menu: some View {
            Panel("Café menu", subtitle: "Drinks by name") {
                let drinks = InlineGraph<String, SimpleEdge<String>>(
                    vertices: ["Espresso", "Cold brew", "Americano", "Macchiato", "Tea", "Chai", "Latte", "Flat white", "Cappuccino"],
                    edges: []
                )
                GraphDiagram(drinks, layout: .grid(columns: 3).ordered(by: <).alignment(.leading).spacing(10).siblingSpacing(28))
                    .graphDiagramStyle(.compact).tint(.brown)
            }
        }

        var radio: some View {
            ExampleState(Optional(3)) { selection in
                Panel("Dispatch radio", subtitle: "Channels clockwise from 1", dark: true) {
                    let channels = InlineGraph(edges: [6, 3, 5, 1, 4, 2].map { (0, $0) })
                    GraphDiagram(
                        channels.indexingIncomingEdges().undirected(),
                        layout: .circular(center: 0).ordered(by: <).spacing(34),
                        selection: selection
                    ) { channel in
                        Text(channel == 0 ? "HQ" : "CH \(channel)")
                    }
                    .graphDiagramStyle(.network).tint(.cyan)
                }
            }
        }

        var agenda: some View {
            Panel("Studio schedule", subtitle: "Recording day · Studio B") {
                let tasks = InlineGraph(edges: [("11:30  Mix", "14:00  Master"), ("09:00  Record", "11:30  Mix")])
                let schedule = GraphDiagramLayout<String>.custom { vertices, _, configuration in
                    var y: CGFloat = 0
                    return vertices.map { item in
                        defer { y += item.size.height + (configuration.spacing ?? 20) }
                        return CGPoint(x: (0.5 - configuration.alignment.x) * item.size.width, y: y + item.size.height / 2)
                    }
                }
                GraphDiagram(tasks, layout: schedule.alignment(.trailing).ordered(by: <).spacing(30).edgeRouting(.orthogonal)) { task in
                    Text(task).monospacedDigit()
                }
                .tint(.purple)
            }
        }

        var hebrew: some View {
            Panel("Pickup options", subtitle: "Hebrew · Leading alignment") {
                let options = InlineGraph(edges: [("איסוף", "סניף"), ("איסוף", "לוקר"), ("איסוף", "חנות")])
                GraphDiagram(
                    options,
                    layout: .layered(axis: .vertical).alignment(.leading)
                        .ordered(by: <).spacing(44).siblingSpacing(12).edgeRouting(.orthogonal)
                )
                .graphDiagramStyle(.flowchart)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he"))
            }
        }
    }
#endif
