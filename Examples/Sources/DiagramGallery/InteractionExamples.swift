#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    @available(macOS 13, *)
    extension GalleryDiagram {
        var permissions: some View {
            ExampleState(Set(["Design", "Research"])) { selection in
                Panel(
                    "Grant project access",
                    subtitle: selection.wrappedValue == ["Design", "Research"]
                        ? "Two roles selected · 3 people inherit access" : "Tap roles or drag to select several vertices"
                ) {
                    let grants = InlineGraph(edges: [
                        ("Design", "Nadia"), ("Design", "Emil"), ("Research", "Rosa"), ("Finance", "Noah"),
                    ])
                    let selected = selection.wrappedValue
                    GraphDiagram(grants, layout: .layered(spacing: 100, siblingSpacing: 12)) { item in
                        HStack {
                            if ["Design", "Research", "Finance"].contains(item) {
                                Image(systemName: selected.contains(item) ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(selected.contains(item) ? Color.indigo : .secondary)
                            }
                            Text(item)
                        }
                    }
                    .vertexSelection(selection, marquee: true)
                    .graphEdgeRouting(.curved)
                }
            }
        }

        var ferryCrossing: some View {
            ExampleState(Optional(SimpleEdge(source: "Eastport", destination: "Muir"))) { selection in
                Panel(
                    "Island ferries",
                    subtitle: selection.wrappedValue?.destination == "Muir" ? "Eastport to Muir · 11:15 departure" : "Select a crossing to highlight it",
                    dark: true
                ) {
                    let lanes = InlineGraph(edges: [("Eastport", "Muir"), ("Eastport", "Haven"), ("Muir", "Cove"), ("Haven", "Cove")])
                    let selected = selection.wrappedValue
                    GraphDiagram(lanes, layout: .layered(spacing: 104, siblingSpacing: 64)) { port in
                        Text(port).fontWeight(.semibold)
                    } edge: { edge in
                        let duration = edge.destination == "Muir" ? 25 : edge.destination == "Haven" ? 40 : 15
                        Text("\(duration) min")
                            .foregroundStyle(edge == selected ? Color.mint : .secondary)
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(.background, in: Capsule())
                    }
                    .edgeSelection(selection)
                    .tint(.mint)
                }
            }
        }

        var seating: some View {
            ExampleState(["Ava": CGSize(width: -22, height: 14)]) { offsets in
                Panel(
                    "Table 4",
                    subtitle: offsets.wrappedValue == ["Ava": CGSize(width: -22, height: 14)]
                        ? "Ava moved closer to Jo · Host seat locked" : "Drag a guest · Host seat locked"
                ) {
                    let seats = InlineGraph<String, SimpleEdge<String>>(vertices: ["Host", "Jo", "Ava", "Kai", "Sam", "Eli"], edges: [])
                    GraphDiagram(seats, layout: .grid(columns: 3, spacing: 54)) { name in
                        HStack(spacing: 4) {
                            if name == "Host" { Image(systemName: "lock.fill").font(.caption) }
                            Text(name)
                        }
                        .frame(width: 50)
                    }
                    .vertexOffsets(offsets, pinned: ["Host"])
                    .vertexTint { $0 == "Host" ? .gray : $0 == "Ava" ? .orange : .indigo }
                    .graphDiagramStyle(.compact)
                }
            }
        }

        var warehouseReader: some View {
            ExampleState(Optional("Cold room")) { selection in
                Panel("Warehouse 2", subtitle: "Follow refrigerated parcels through the depot") {
                    let lanes = InlineGraph(edges: [
                        ("Inbound", "Sort"), ("Sort", "Shelves"), ("Sort", "Cold room"), ("Sort", "Bulk"),
                        ("Shelves", "Dispatch"), ("Cold room", "Dispatch"), ("Bulk", "Dispatch"),
                    ])
                    GraphDiagramReader(lanes) { proxy in
                        VStack(spacing: 16) {
                            GraphDiagram(lanes, layout: .layered(spacing: 46, siblingSpacing: 20), selection: selection)
                                .graphPannable()
                                .graphZoomable(0.5 ... 4)
                                .graphDiagramStyle(.compact)
                                .graphEdgeRouting(.curved)
                                .frame(width: 446, height: 158)
                                .background(.white, in: RoundedRectangle(cornerRadius: 10))
                            HStack(spacing: 18) {
                                Button {
                                    proxy.focus(on: "Cold room", scale: 2)
                                } label: {
                                    Label("Cold room", systemImage: "snowflake")
                                }
                                Spacer()
                                Button {
                                    proxy.zoom(by: 0.8)
                                } label: {
                                    Image(systemName: "minus.magnifyingglass")
                                }
                                Button {
                                    proxy.zoom(by: 1.25)
                                } label: {
                                    Image(systemName: "plus.magnifyingglass")
                                }
                                Button {
                                    proxy.zoomToFit()
                                } label: {
                                    Label("Fit", systemImage: "arrow.up.left.and.arrow.down.right")
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.indigo)
                            .frame(width: 422)
                        }
                    }
                }
            }
        }

        var sensorReadout: some View { ProbeMonitor() }
        var patchBay: some View { PatchBay() }
        var moderation: some View { Moderation() }
    }

    @available(macOS 13, *)
    private struct ProbeMonitor: View {
        @State private var hovered: Int? = 3

        var body: some View {
            Panel("Cold storage", subtitle: "Storage limit · 4 °C", dark: true) {
                let readings = [1: "2.3 °C", 2: "3.1 °C", 3: "5.2 °C"]

                let probes = InlineGraph(edges: [(0, 1), (0, 2), (0, 3)])
                GraphDiagram(probes, layout: .layered(axis: .vertical, spacing: 50, siblingSpacing: 26)) { id in
                    HStack {
                        Image(systemName: id == 0 ? "antenna.radiowaves.left.and.right" : "thermometer")
                        Text(id == 0 ? "Gateway" : "Probe \(id)")
                    }
                    .overlay(alignment: .bottom) {
                        if id == hovered && id != 0 {
                            Text(readings[id, default: ""]).bold().monospacedDigit()
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .foregroundStyle(.black).background(.orange, in: Capsule())
                                .offset(y: 44)
                        }
                    }
                }
                .vertexTint { $0 == hovered ? .orange : .mint }
                .edgeTint { $0.destination == hovered ? .orange : nil }
                .onVertexHover { id, inside in
                    if inside { hovered = id } else if hovered == id { hovered = nil }
                }
                .graphEdgeRouting(.orthogonal)
                .padding(.bottom, 40)
            }
        }

    }

    @available(macOS 13, *)
    private struct PatchBay: View {
        @State private var pairs = [("Mic", "Preamp"), ("Preamp", "Mixer"), ("Synth", "Mixer"), ("Mixer", "Recorder")]

        var body: some View {
            Panel("Studio patch bay", subtitle: "Drag a socket to a destination to add a cable") {
                let cables = InlineGraph(vertices: ["Mic", "Preamp", "Monitor", "Synth", "Mixer", "Recorder"], edges: pairs)
                GraphDiagram(cables, layout: .grid(columns: 3, spacing: 52)) { channel in
                    Text(channel).font(.body.monospaced()).frame(width: 70)
                }
                .onConnectVertices { pairs.append(($0, $1)) }
                .tint(.teal)
                .padding(.top, 6)
            }
        }

    }

    @available(macOS 13, *)
    private struct Moderation: View {
        @State private var opened = "Review"
        @State private var selected: String? = "Review"
        @FocusState private var focus: String?

        var body: some View {
            Panel("Review queue", subtitle: "Flagged posts · \(opened)") {
                let states = InlineGraph(edges: [("Inbox", "Review"), ("Review", "Publish"), ("Review", "Archive")])
                let totals = ["Inbox": 32, "Review": 6, "Publish": 91, "Archive": 15]
                GraphDiagram(states, layout: .layered(spacing: 46), selection: $selected) { state in
                    VStack(spacing: 2) {
                        Text(totals[state, default: 0], format: .number).font(.title2.bold().monospacedDigit())
                        Text(state).font(.caption)
                    }
                    .frame(width: 60)
                }
                .onVertexTap { opened = $0 }
                .vertexContextMenu { state in Button("Open \(state)") { opened = state } }
                .focusedVertex($focus)
                .graphDiagramStyle(.flowchart)
                .tint(.purple)
            }
        }
    }
#endif
