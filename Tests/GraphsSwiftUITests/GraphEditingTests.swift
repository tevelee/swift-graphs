#if canImport(SwiftUI) && !os(tvOS)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct GraphEditingTests {
        private struct Circuit: Equatable {
            var offsets: [Int: CGSize] = [:]
            var wires: [SimpleEdge<Int>] = []
        }

        @available(macOS 13, iOS 16, watchOS 9, *)
        @Test func oneHistoryCoversMovesConnectionsAndReconnections() {
            var history = GraphEditHistory(Circuit())
            let binding = Binding(get: { history }, set: { history = $0 })
            let graph = InlineGraph(edges: [(1, 2)])
            let editor = GraphDiagram(graph)
                .vertexOffsets(binding.value.offsets)
                .onConnectVertices { source, destination in
                    history.value.wires.append(SimpleEdge(source: source, destination: destination))
                }
                .onReconnectEdge { edge, endpoint, vertex in
                    guard endpoint == .destination, let index = history.value.wires.firstIndex(of: edge) else { return }
                    history.value.wires[index] = SimpleEdge(source: edge.source, destination: vertex)
                }
                .interaction
            let offset = CGSize(width: 8, height: -20)
            editor.move(1, by: offset)
            editor.connect(1, to: 2)
            let connected = history.value
            editor.reconnect(SimpleEdge(source: 1, destination: 2), endpoint: .destination, to: 3)
            #expect(history.value.wires == [SimpleEdge(source: 1, destination: 3)])
            history.undo()
            #expect(history.value == connected)
            history.undo()
            #expect(history.value.offsets[1] == offset)
            history.undo()
            #expect(history.value == Circuit())
            #expect(!history.canUndo)
            history.redo()
            history.redo()
            #expect(history.value == connected)
            editor.reconnect(SimpleEdge(source: 1, destination: 2), endpoint: .destination, to: nil)
            editor.reconnect(SimpleEdge(source: 1, destination: 2), endpoint: .destination, to: 2)
            #expect(history.canRedo)
            editor.move(1, by: offset)
            #expect(!history.canRedo)
        }

        @Test func undoingAGroupExpansionInAnotherTaskLeavesTheEditorUnchanged() async {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let view = GraphClusterProjection(graph, groupedBy: { $0 / 2 }, expanded: [1])
            var history = GraphEditHistory(view.vertices())
            history.value = GraphClusterProjection(graph, groupedBy: { $0 / 2 }, expanded: [0, 1]).vertices()

            let (restored, vertices) = await Task.detached { [history] in
                var copy = history
                copy.undo()
                return (copy, view.vertices())
            }.value
            #expect(restored.value == vertices)
            #expect(restored.canRedo)
            #expect(history.value.count == 3)
            #expect(!history.canRedo)
        }

        @Test func groupedEditsAndHistoryLimits() {
            var history = GraphEditHistory(Circuit(), limit: 2)
            history.value.offsets[1] = .zero
            let initial = history.value
            history.edit {
                $0.offsets[2] = .zero
                $0.wires.append(SimpleEdge(source: 1, destination: 2))
            }
            history.value.offsets[3] = .zero
            history.undo()
            #expect(history.value.wires.count == 1)
            history.undo()
            #expect(history.value == initial)
            #expect(!history.canUndo)
        }

        @available(macOS 13, iOS 16, watchOS 9, *)
        @Test func snapsTheActualCenterToTheGridIncludingPriorOffsets() {
            let interaction = GraphDiagram(InlineGraph(edges: [(1, 2)]))
                .vertexOffsets(.constant([1: CGSize(width: 2, height: 8)]))
                .snapToGrid(spacing: 16)
                .interaction
            let frames = [1: CGRect(x: 0, y: 0, width: 18, height: 22)]
            let snap = interaction.preview(1, by: CGSize(width: -18, height: 8), frames: frames)
            #expect(snap.translation == CGSize(width: -19, height: 5))
            #expect(snap.guides.isEmpty)
        }

        @available(macOS 13, iOS 16, watchOS 9, *)
        @Test func guidesChooseTheNearestCenterIndependentlyAndOverrideGridOnlyOnMatchedAxes() {
            let interaction = GraphDiagram(InlineGraph(edges: [(1, 2), (1, 3)]))
                .vertexOffsets(.constant([2: CGSize(width: 4, height: 0)]), pinned: [2])
                .snapToGrid(spacing: 16)
                .vertexAlignmentGuides(tolerance: 4)
                .interaction
            let frames = [
                1: CGRect(x: 0, y: 0, width: 20, height: 20),
                2: CGRect(x: 31, y: 140, width: 20, height: 20),
                3: CGRect(x: 40, y: 60, width: 20, height: 20),
            ]
            let aligned = interaction.preview(1, by: CGSize(width: 37, height: 62), frames: frames)
            #expect(aligned.translation == CGSize(width: 35, height: 60))
            #expect(aligned.guides.boundingRect.maxY >= 150)
            let partial = interaction.preview(1, by: CGSize(width: 41, height: 78), frames: frames)
            #expect(partial.translation == CGSize(width: 40, height: 78))
            let away = interaction.preview(1, by: CGSize(width: 14, height: 13), frames: frames)
            #expect(away.guides.isEmpty)
        }

        @available(macOS 13, iOS 16, watchOS 9, *)
        @Test func reconnectHandlesFollowTheActualRouteAndTheCurrentSelection() {
            let edge = SimpleEdge(source: 1, destination: 2)
            let editor = GraphDiagram(InlineGraph(edges: [(1, 2), (2, 1)]))
                .onReconnectEdge { _, _, _ in }
                .edgeSelection(.constant(edge))
                .interaction
            let start = CGPoint(x: 15, y: 20)
            let end = CGPoint(x: 117, y: 215)
            let path = Path { line in
                line.move(to: start)
                line.addQuadCurve(to: end, control: CGPoint(x: 40, y: 80))
            }
            #expect(editor.handles(for: edge, path: path)?.source == start)
            #expect(editor.handles(for: edge, path: path)?.destination == end)
            #expect(editor.handles(for: edge, path: Path()) == nil)
            #expect(editor.handles(for: SimpleEdge(source: 2, destination: 1), path: path) == nil)
        }
    }
#endif
