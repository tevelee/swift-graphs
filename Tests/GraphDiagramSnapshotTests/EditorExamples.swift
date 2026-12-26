#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension DiagramSnapshots {
        var lightingGrid: some View { LightingPlan() }
        var mixingDesk: some View { Mixer() }
        var deliveryHistory: some View { RouteEditor() }
    }

    @available(macOS 13, *)
    private struct LightingPlan: View {
        @State private var offsets = ["Fill": CGSize(width: -20, height: -20)]

        var body: some View {
            Panel("Portrait lighting", subtitle: "20 pt grid · Camera locked", dark: true) {
                let plan = InlineGraph(
                    vertices: ["Key", "Fill", "Subject", "Camera"],
                    edges: [
                        ("Key", "Subject"), ("Fill", "Subject"), ("Camera", "Subject"),
                    ]
                )
                let centers = [
                    "Key": CGPoint(x: 0, y: 0), "Fill": CGPoint(x: 340, y: 20),
                    "Subject": CGPoint(x: 160, y: 80), "Camera": CGPoint(x: 160, y: 180),
                ]
                GraphDiagram(plan, layout: .positioned { centers[$0, default: .zero] }) { vertex in
                    HStack(spacing: 5) {
                        Image(systemName: vertex == "Camera" ? "lock.fill" : vertex == "Subject" ? "person.fill" : "lightbulb.fill")
                        Text(vertex).fontWeight(.semibold)
                    }
                    .frame(width: 100, height: 20)
                    .font(.caption)
                    .foregroundStyle(vertex == "Camera" ? Color.cyan : .white)
                    .background(Color(red: 0.13, green: 0.20, blue: 0.29), in: Capsule())
                }
                .vertexOffsets($offsets, pinned: ["Camera"])
                .snapToGrid(spacing: 20)
                .vertexAlignmentGuides()
                .graphBackground { _ in GraphGrid(.lines, spacing: 20, color: .white.opacity(0.18)) }
                .graphDiagramStyle(.plain)
            }
        }
    }

    @available(macOS 13, *)
    private struct Mixer: View {
        @State private var selected: SimpleEdge<String>? = SimpleEdge(source: "Vocals", destination: "Main")
        @State private var wires = [
            SimpleEdge(source: "Vocals", destination: "Main"),
            SimpleEdge(source: "Guitar", destination: "Monitor"),
        ]

        var body: some View {
            Panel("Live mix", subtitle: "Drag either ring to reroute the selected channel") {
                let desk = InlineGraph(vertices: ["Vocals", "Main", "Guitar", "Monitor"], edges: wires)
                GraphDiagram(desk, layout: .grid(columns: 2, spacing: 84)) { port in
                    Label(port, systemImage: icon(port)).frame(width: 102, alignment: .leading)
                }
                .edgeSelection($selected)
                .onReconnectEdge { edge, endpoint, port in
                    guard let index = wires.firstIndex(of: edge) else { return }
                    let source = endpoint == .source ? port : edge.source
                    let destination = endpoint == .destination ? port : edge.destination
                    guard ["Vocals", "Guitar"].contains(source), ["Main", "Monitor"].contains(destination) else { return }
                    let replacement = SimpleEdge(source: source, destination: destination)
                    wires[index] = replacement
                    selected = replacement
                }
                .tint(.indigo)
            }
        }

        private func icon(_ port: String) -> String {
            switch port {
                case "Vocals": "mic.fill"
                case "Guitar": "guitars.fill"
                case "Monitor": "headphones"
                default: "speaker.wave.2.fill"
            }
        }
    }

    @available(macOS 13, *)
    private struct RouteEditor: View {
        private struct Route: Equatable {
            var offsets: [String: CGSize] = [:]
            var legs = [SimpleEdge(source: "Depot", destination: "Quay")]
        }

        @State private var history: GraphEditHistory<Route> = {
            var edits = GraphEditHistory(Route())
            edits.value.legs.append(SimpleEdge(source: "Quay", destination: "Market"))
            edits.value.legs.append(SimpleEdge(source: "Market", destination: "Park"))
            edits.undo()
            return edits
        }()

        var body: some View {
            Panel("Courier route", subtitle: "Drag from a dot to add a delivery leg") {
                let stops = ["Depot", "Quay", "Park", "Market"]
                let graph = InlineGraph(vertices: stops, edges: history.value.legs)
                VStack(spacing: 20) {
                    GraphDiagram(graph, layout: .grid(columns: 2, spacing: 62)) { name in
                        Text(name).fontWeight(.semibold).frame(width: 88)
                    }
                    .vertexOffsets($history.value.offsets, pinned: ["Depot"])
                    .vertexAlignmentGuides()
                    .onConnectVertices { source, destination in
                        let leg = SimpleEdge(source: source, destination: destination)
                        if !history.value.legs.contains(leg) { history.value.legs.append(leg) }
                    }
                    .tint(.teal)
                    Divider()
                    HStack {
                        Button {
                            history.undo()
                        } label: {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                        }
                        .disabled(!history.canUndo)
                        Spacer()
                        Button {
                            history.redo()
                        } label: {
                            Label("Redo", systemImage: "arrow.uturn.forward")
                        }
                        .disabled(!history.canRedo)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.indigo)
                }
                .frame(width: 320)
            }
        }
    }
#endif
