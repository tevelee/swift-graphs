import Graphs
import GraphsSwiftUI
import SwiftUI

struct Playground: View {
    @Binding var workspace: Workspace
    @State private var inspector = true
    @State private var adding = false
    @State private var name = ""

    private var drawing: Drawing { workspace.history.value }
    private var settings: Presentation { workspace.settings }

    var body: some View {
        HStack(spacing: 0) {
            GraphDiagramReader(drawing.graph) { proxy in
                VStack(spacing: 0) {
                    controls(proxy)
                        .background(Color(nsColor: .windowBackgroundColor))
                    Divider()
                    ZStack {
                        Color(nsColor: .textBackgroundColor)
                        if drawing.names.isEmpty {
                            Button("Add your first vertex") { adding = true }
                        } else {
                            canvas
                        }
                    }
                    Divider()
                    status(proxy)
                        .background(Color(nsColor: .windowBackgroundColor))
                }
            }
            if inspector {
                Divider()
                AppearanceInspector(settings: $workspace.settings)
            }
        }
        .toolbar {
            Button {
                workspace.history.undo()
                workspace.deselect()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
            }
            .disabled(!workspace.history.canUndo)
            .keyboardShortcut("z")
            Button {
                workspace.history.redo()
                workspace.deselect()
            } label: {
                Label("Redo", systemImage: "arrow.uturn.forward")
            }
            .disabled(!workspace.history.canRedo)
            .keyboardShortcut("z", modifiers: [.command, .shift])
            Button {
                inspector.toggle()
            } label: {
                Label("Toggle inspector", systemImage: "sidebar.right")
            }
        }
    }

    private var canvas: some View {
        var diagram = GraphDiagram(drawing.graph, layout: settings.layout(for: drawing.names), selection: $workspace.vertex) { vertex in
            HStack(spacing: 5) {
                if drawing.pinned.contains(vertex) { Image(systemName: "lock.fill") }
                Text(vertex).fontWeight(.medium).lineLimit(1)
            }
        } edge: { edge in
            if settings.labels, let index = drawing.edges.firstIndex(of: edge) {
                Text("#\(index + 1)").monospacedDigit()
            }
        }
        .vertexOffsets($workspace.history.value.offsets, pinned: drawing.pinned)
        .onVertexDrag { vertex, _ in
            if workspace.vertex != vertex {
                workspace.vertex = vertex
                workspace.edge = nil
            }
        }
        .edgeSelection($workspace.edge)
        .onVertexTap { _ in workspace.edge = nil }
        .onEdgeTap { _ in workspace.vertex = nil }
        .onReconnectEdge { edge, endpoint, target in
            let source = endpoint == .source ? target : edge.source
            let destination = endpoint == .destination ? target : edge.destination
            workspace.connect(source, destination, replacing: edge)
        }
        .graphPannable()
        .graphZoomable(0.15 ... 4)

        if settings.labels { diagram = diagram.edgeLabelPosition() }
        if settings.guides { diagram = diagram.vertexAlignmentGuides() }
        if settings.snap {
            diagram = diagram.snapToGrid(spacing: settings.gridSpacing)
                .graphBackground { _ in GraphGrid(.lines, spacing: settings.gridSpacing, color: .secondary.opacity(0.14)) }
        }
        if workspace.connecting {
            diagram = diagram.onConnectVertices { source, destination in workspace.connect(source, destination) }
        }
        return
            diagram
            .vertices(settings.style)
            .edges(dashed: settings.dashed)
            .graphEdgeRouting(settings.routing)
            .graphArrowhead(settings.arrow)
            .tint(settings.color)
    }

    private func controls(_ proxy: GraphDiagramProxy<String, LinkEdge>) -> some View {
        HStack(spacing: 12) {
            Menu {
                ForEach(Sample.allCases, id: \.self) { sample in
                    Button(sample.rawValue) {
                        proxy.resetViewport()
                        workspace.history.value = Drawing(sample)
                        workspace.deselect()
                    }
                }
            } label: {
                Text(drawing.sample.rawValue)
            }
            .fixedSize()
            .help("Load a graph. Undo restores the previous graph.")
            Spacer()
            Button {
                adding = true
            } label: {
                Label("Vertex", systemImage: "plus")
            }
            .popover(isPresented: $adding) { newVertex }
            Toggle(isOn: $workspace.connecting) {
                Label("Connect", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            }
            .toggleStyle(.button)
            .help("Show connection handles")
            Button {
                if let vertex = workspace.vertex {
                    workspace.history.value.pinned.formSymmetricDifference([vertex])
                }
            } label: {
                let pinned = workspace.vertex.map(drawing.pinned.contains) == true
                Label(pinned ? "Unpin" : "Pin", systemImage: pinned ? "pin.slash" : "pin")
            }
            .labelStyle(.iconOnly)
            .help("Pin or unpin the selected vertex")
            .disabled(workspace.vertex == nil)
            Button {
                workspace.deleteSelection()
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .labelStyle(.iconOnly)
            .help("Delete the selected vertex or edge")
            .disabled(workspace.vertex == nil && workspace.edge == nil)
            Button {
                workspace.history.value.offsets = [:]
            } label: {
                Label("Reset positions", systemImage: "arrow.counterclockwise")
            }
            .labelStyle(.iconOnly)
            .help("Reset dragged positions")
            .disabled(drawing.offsets.isEmpty)
        }
        .padding(12)
    }

    private var newVertex: some View {
        VStack(alignment: .leading) {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            Text("New vertex").font(.headline)
            TextField("Name", text: $name)
            if drawing.names.contains(trimmed) { Text("Choose a unique name.").foregroundStyle(.secondary) }
            HStack {
                Spacer()
                Button("Cancel") { adding = false }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    workspace.history.value.names.append(trimmed)
                    workspace.vertex = trimmed
                    workspace.edge = nil
                    adding = false
                    name = ""
                }
                .disabled(trimmed.isEmpty || drawing.names.contains(trimmed))
                .keyboardShortcut(.defaultAction)
            }
        }
        .frame(width: 220)
        .padding()
    }

    private func hint(_ proxy: GraphDiagramProxy<String, LinkEdge>) -> String {
        if drawing.names.isEmpty { return "Add two vertices, then turn on Connect." }
        if workspace.connecting { return "Drag a dot to another vertex to connect them." }
        if let edge = workspace.edge { return "\(edge.source) → \(edge.destination) · Drag a ring to reconnect." }
        if let vertex = workspace.vertex {
            if drawing.pinned.contains(vertex) { return "\(vertex) is pinned. Unpin it to move it." }
            if let frame = proxy.frame(of: vertex) {
                return "\(vertex) · Center (\(Int(frame.midX.rounded())), \(Int(frame.midY.rounded())))"
            }
        }
        return "Drag a vertex to move it. Drag empty space to pan."
    }

    private func status(_ proxy: GraphDiagramProxy<String, LinkEdge>) -> some View {
        HStack(spacing: 12) {
            let message = hint(proxy)
            Text(message).font(.callout).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).help(message)
            Spacer()
            Button {
                proxy.zoom(by: 0.8)
            } label: {
                Label("Zoom out", systemImage: "minus.magnifyingglass")
            }
            Button {
                proxy.zoom(by: 1.25)
            } label: {
                Label("Zoom in", systemImage: "plus.magnifyingglass")
            }
            Button("Fit") { proxy.zoomToFit(padding: 36) }
            Button("100%") { proxy.resetViewport() }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(12)
    }
}
