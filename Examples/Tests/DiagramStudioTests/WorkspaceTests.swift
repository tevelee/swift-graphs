import Graphs
import GraphsSwiftUI
import SwiftUI
import Testing

@testable import DiagramStudio

@Test func deletingAVertexIsOneReversibleEdit() {
    var workspace = Workspace()
    workspace.history.value.offsets["Review"] = CGSize(width: 4, height: 12)
    workspace.history.value.pinned.insert("Review")
    workspace.vertex = "Review"
    let before = workspace.history.value
    workspace.deleteSelection()
    let after = workspace.history.value
    #expect(workspace.vertex == nil)
    #expect(!after.names.contains("Review"))
    #expect(!after.pinned.contains("Review"))
    #expect(after.offsets["Review"] == nil)
    #expect(after.edges.count == before.edges.count - 3)
    #expect(after.edges.allSatisfy { $0.source != "Review" && $0.destination != "Review" })
    workspace.history.undo()
    #expect(workspace.history.value == before)
    workspace.history.redo()
    #expect(workspace.history.value == after)
}

@Test func reconnectingAnEdgeKeepsItsPlaceAndSelection() throws {
    var workspace = Workspace()
    let before = workspace.history.value.edges
    let edge = try #require(before.first)
    workspace.connect("Copy", "Copy", replacing: edge)
    workspace.connect("Brief", "Copy", replacing: edge)
    #expect(!workspace.history.canUndo)
    workspace.connect("Design", "Copy", replacing: edge)
    let moved = SimpleEdge(source: "Design", destination: "Copy")
    #expect(workspace.edge == moved)
    #expect(workspace.history.value.edges == [moved] + before.dropFirst())
    workspace.history.undo()
    #expect(workspace.history.value.edges == before)
}

@Test(arguments: Sample.allCases, Presentation.Arrangement.allCases)
func everyLayoutCanDisplayEverySample(_ sample: Sample, _ arrangement: Presentation.Arrangement) throws {
    let drawing = Drawing(sample)
    var presentation = Presentation()
    presentation.arrangement = arrangement
    let edges = try drawing.edges.map { edge in
        let source = try #require(drawing.names.firstIndex(of: edge.source))
        let destination = try #require(drawing.names.firstIndex(of: edge.destination))
        return GraphDiagramConnection(source: source, destination: destination)
    }
    let layout = presentation.layout(for: drawing.names)
    let placement = layout.prepare(drawing.names, edges, true)
    let positions = placement.positions(drawing.names.map { CGSize(width: 10 * $0.count, height: 28) })
    #expect(positions.count == drawing.names.count)
    #expect(positions.allSatisfy { $0.x.isFinite && $0.y.isFinite })
    #expect(placement.routes.count == drawing.edges.count)
}
