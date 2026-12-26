#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var pastryTree: some View {
            Panel("Morning bake", subtitle: "Two doughs for five pastries") {
                let menu = InlineGraph(edges: [
                    ("Pastries", "Laminated"), ("Pastries", "Choux"),
                    ("Laminated", "Croissant"), ("Laminated", "Danish"), ("Laminated", "Palmier"),
                    ("Choux", "Éclair"), ("Choux", "Paris-Brest"),
                ])
                GraphDiagram(menu, layout: .tree(root: "Pastries").edgeRouting(.curved).siblingSpacing(14)) { item in
                    Text(item).font(.system(size: 16, weight: .medium, design: .serif))
                }
                .tint(.brown)
            }
        }

        var fileOutline: some View {
            Panel("Field notes", subtitle: "Two expeditions in the project archive", dark: true) {
                let folders = InlineGraph(edges: [
                    ("Archive", "Alps"), ("Archive", "Dolomites"), ("Alps", "Tracks.gpx"),
                    ("Alps", "Route.md"), ("Dolomites", "Summit.jpg"),
                ])
                GraphDiagram(folders, layout: .tree(root: "Archive", axis: .horizontal).ordered(by: <).edgeRouting(.orthogonal)) { name in
                    Label(name, systemImage: name.contains(".") ? "doc" : "folder.fill")
                        .font(.body.monospaced())
                }
                .vertexTint { $0.contains(".") ? .white : .cyan }
                .graphDiagramStyle(.plain)
            }
        }

        var radioHops: some View {
            Panel("Rescue radio", subtitle: "Three relay stations reach six field teams", dark: true) {
                let links = InlineGraph(edges: [
                    ("Base", "N"), ("Base", "SE"), ("Base", "SW"),
                    ("N", "01"), ("N", "02"), ("SE", "03"), ("SE", "04"), ("SW", "05"), ("SW", "06"),
                ])
                GraphDiagram(links.indexingIncomingEdges().undirected(), layout: .radial(root: "Base").spacing(22)) { station in
                    Text(station).font(.callout.monospaced().bold())
                }
                .vertexTint { $0 == "Base" ? .orange : Int($0) == nil ? .cyan : .mint }
                .graphDiagramStyle(.network)
            }
        }

        var researchNetwork: some View {
            Panel("Coauthors", subtitle: "Mira and Jan connect two research groups") {
                let papers = InlineGraph(edges: [
                    ("Mira", "Sam"), ("Sam", "Ana"), ("Ana", "Mira"),
                    ("Mira", "Jan"), ("Jan", "Eli"), ("Eli", "Ivo"), ("Ivo", "Jan"),
                ])
                let network = papers.indexingIncomingEdges().undirected()
                GraphDiagram(network, layout: .forceDirected().spacing(20))
                    .vertexTint { ["Mira", "Sam", "Ana"].contains($0) ? .purple : .teal }
                    .edgeTint { network.source(of: $0) == "Mira" && network.destination(of: $0) == "Jan" ? .orange : nil }
                    .graphDiagramStyle(.network)
            }
        }

        var climbingPartners: some View {
            Panel("Climbing club", subtitle: "Weekend partners · Pia is looking for a partner", dark: true) {
                let climbs = InlineGraph(
                    vertices: ["Pia"],
                    edges: [
                        ("Luca", "Iris"), ("Iris", "Ali"), ("Ali", "Mae"), ("Mae", "Luca"),
                        ("Ali", "Rosa"), ("Luca", "Kim"),
                    ]
                )
                GraphDiagram(climbs.indexingIncomingEdges().undirected(), layout: .forceDirected(iterations: 80).spacing(14)) { name in
                    Label(name, systemImage: name == "Pia" ? "person.badge.plus" : "figure.climbing")
                }
                .vertexTint { $0 == "Pia" ? .yellow : .mint }
                .graphDiagramStyle(.compact)
            }
        }

        var tutoring: some View {
            Panel("After-school tutoring", subtitle: "Available tutors for each subject") {
                let matches = InlineGraph(edges: [
                    ("Hana", "Biology"), ("Hana", "Chemistry"), ("Zoe", "Chemistry"),
                    ("Zoe", "Maths"), ("Ari", "Maths"), ("Ari", "Physics"),
                ])
                let subjects = ["Biology", "Chemistry", "Maths", "Physics"]
                GraphDiagram(matches, layout: .bipartite().spacing(138).siblingSpacing(15).edgeRouting(.curved)) { name in
                    if subjects.contains(name) {
                        Text(name).frame(width: 80)
                    } else {
                        Label(name, systemImage: "person.fill").frame(width: 62, alignment: .leading)
                    }
                }
                .vertexTint { subjects.contains($0) ? .blue : .orange }
            }
        }

        var farmSuppliers: some View {
            Panel("Market garden", subtitle: "Three local growers supply the Saturday stall") {
                let produce = InlineGraph(edges: [
                    ("Orchard", "Pears"), ("Orchard", "Apples"), ("Hill Farm", "Apples"),
                    ("Hill Farm", "Plums"), ("Riverside", "Plums"), ("Riverside", "Cherries"),
                ])
                let growers = ["Orchard", "Hill Farm", "Riverside"]
                GraphDiagram(produce, layout: .bipartite(axis: .vertical).spacing(horizontal: 20, vertical: 76)) { name in
                    Label(name, systemImage: growers.contains(name) ? "house.fill" : "leaf.fill")
                        .font(.callout.weight(.medium))
                }
                .vertexTint { growers.contains($0) ? .brown : .green }
                .graphDiagramStyle(.compact)
            }
        }

        var serviceTiers: some View {
            Panel("Edge services", subtitle: "Gateway in the center · One database per service") {
                let services = InlineGraph(edges: [
                    ("API", "Auth"), ("API", "Shop"), ("API", "Feed"),
                    ("Auth", "Users"), ("Shop", "Orders"), ("Feed", "Posts"),
                ])
                GraphDiagram(services, layout: .concentric().startAngle(.degrees(90)).spacing(16)) { service in
                    Text(service).font(.callout.monospaced().bold())
                }
                .vertexTint { ["Users", "Orders", "Posts"].contains($0) ? .teal : .indigo }
                .graphDiagramStyle(.compact)
            }
        }

        var studioLanes: some View {
            Panel("Studio handoff", subtitle: "Picture and sound meet at the final export", dark: true) {
                let edit = InlineGraph(edges: [
                    ("Shoot", "Cut"), ("Cut", "Grade"), ("Grade", "Export"),
                    ("Record", "Clean"), ("Clean", "Mix"), ("Mix", "Export"),
                ])
                let picture = ["Shoot", "Cut", "Grade", "Export"]
                let lanes = GraphDiagramLayout<String>.swimlane { picture.contains($0) }.spacing(horizontal: 40, vertical: 44)
                GraphDiagram(edit, layout: lanes.edgeRouting(.curved)) { stage in
                    Label(stage, systemImage: picture.contains(stage) ? "film" : "waveform")
                }
                .vertexTint { picture.contains($0) ? .cyan : .orange }
                .graphDiagramStyle(.flowchart)
            }
        }

        var flightTimeline: some View {
            Panel("Flight 408", subtitle: "Gate opening and baggage loading start together") {
                let tasks = InlineGraph(edges: [
                    ("Check-in", "Gate open"), ("Gate open", "Boarding"), ("Boarding", "Depart"),
                    ("Check-in", "Load bags"), ("Load bags", "Hold shut"), ("Hold shut", "Depart"),
                ])
                let times = ["Check-in": "06:00", "Gate open": "07:00", "Load bags": "07:00", "Boarding": "07:10", "Hold shut": "07:10", "Depart": "07:30"]
                GraphDiagram(tasks, layout: .timeline { times[$0, default: ""] }.edgeRouting(.curved)) { task in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(times[task, default: ""]).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        Text(task).bold()
                    }
                }
                .vertexTint { ["Load bags", "Hold shut"].contains($0) ? .teal : .indigo }
            }
        }
    }
#endif
