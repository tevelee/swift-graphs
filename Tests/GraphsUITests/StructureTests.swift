#if canImport(SwiftUI)
    import Graphs
    import GraphsUI
    import SwiftUI
    import Testing

    /// Styles that put the parts of a diagram together on their own.
    @MainActor
    struct StructureTests {
        private let chain = [("A", "B"), ("B", "C")]

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        private func box(_ paint: Picture.Paint, width: CGFloat = 40, height: CGFloat = 20) -> some View {
            paint.color.frame(width: width, height: height)
        }

        private func isClose(_ a: CGPoint?, _ b: CGPoint, within distance: CGFloat = 0.6) -> Bool {
            a.map { hypot($0.x - b.x, $0.y - b.y) <= distance } ?? false
        }

        // MARK: - Containers

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func verticesCanGoIntoAStack() throws {
            let column = TestDiagramStyle { configuration in
                VStack(alignment: .leading, spacing: 30) { configuration.vertices }.graphBackground { _ in configuration.edges }
            }
            let found = try Drawing(chain, column, sizes: ["B": CGSize(width: 80, height: 20)])
            #expect(found.picture?.width == 80 && found.picture?.height == 120)
            #expect(found.frames["B"] == CGRect(x: 0, y: 50, width: 80, height: 20))
            #expect(found.frames["C"] == CGRect(x: 0, y: 100, width: 40, height: 20))
            // A direct line from the middle of A at 20, 10 to the middle of B at 40, 60.
            #expect(isClose(found.line("A", "B")?.point(at: 0), CGPoint(x: 24, y: 20)))
            #expect(isClose(found.line("A", "B")?.point(at: 1), CGPoint(x: 36, y: 50)))
            #expect(found.edge("A", "B")?.isReversed == false)
            #expect(found.picture?.paint(x: 30, y: 35) == .black)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func verticesCanGoIntoSeveralContainers() throws {
            // Two columns: everything that starts something, and the rest.
            let columns = TestDiagramStyle { configuration in
                HStack(spacing: 60) {
                    VStack(spacing: 10) { configuration.vertices.filter { $0.incomingCount == 0 } }
                    VStack(spacing: 10) { ForEach(configuration.vertices.filter { $0.incomingCount > 0 }.reversed()) { $0 } }
                }
                .graphBackground { _ in configuration.edges }
            }
            let found = try Drawing([("A", "C"), ("A", "D"), ("B", "D")], columns)
            #expect(found.frames["A"] == CGRect(x: 0, y: 0, width: 40, height: 20) && found.frames["B"] == CGRect(x: 0, y: 30, width: 40, height: 20))
            #expect(found.frames["D"] == CGRect(x: 100, y: 0, width: 40, height: 20) && found.frames["C"] == CGRect(x: 100, y: 30, width: 40, height: 20))
            #expect(isClose(found.line("A", "D")?.point(at: 0), CGPoint(x: 40, y: 10)))
            #expect(isClose(found.line("A", "D")?.point(at: 1), CGPoint(x: 100, y: 10)))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func verticesCanGoIntoAGridAndYourOwnLayout() throws {
            struct Diagonal: Layout {
                func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
                    CGSize(width: 60 * subviews.count, height: 60 * subviews.count)
                }
                func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) {
                    for (index, subview) in subviews.enumerated() {
                        subview.place(at: CGPoint(x: bounds.minX + CGFloat(60 * index), y: bounds.minY + CGFloat(60 * index)), proposal: .unspecified)
                    }
                }
            }
            let diagonal = TestDiagramStyle { configuration in Diagonal { configuration.vertices }.graphBackground { _ in configuration.edges } }
            #expect(try Drawing(chain, diagonal).frames["C"] == CGRect(x: 120, y: 120, width: 40, height: 20))
            let grid = TestDiagramStyle { configuration in
                Grid(horizontalSpacing: 20, verticalSpacing: 30) {
                    GridRow { ForEach(configuration.vertices.prefix(2)) { $0 } }
                    GridRow { ForEach(configuration.vertices.dropFirst(2)) { $0 } }
                }
                .graphBackground { _ in configuration.edges }
            }
            let found = try Drawing(chain, grid)
            #expect(found.frames["B"] == CGRect(x: 60, y: 0, width: 40, height: 20) && found.frames["C"] == CGRect(x: 0, y: 50, width: 40, height: 20))
            #expect(found.edges.count >= 2)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aStyleCanLeaveOutVertices() throws {
            var missing: CGRect? = .zero
            func note(_ proxy: GraphProxy) -> Color {
                missing = proxy.frame(of: "C")
                return .clear
            }
            let some = TestDiagramStyle { configuration in
                configuration.vertices.filter { $0.id != AnyHashable("C") }.arranged(by: .layered(layerSpacing: 30))
                    .graphBackground { proxy in
                        configuration.edges
                        note(proxy)
                    }
            }
            let found = try Drawing(chain, some)
            #expect(found.picture?.height == 70)
            #expect(found.line("A", "B") != nil && found.line("B", "C") == nil)
            #expect(missing == nil)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLayoutGetsNoEdgesOfVerticesThatAreLeftOut() throws {
            final class Notes: @unchecked Sendable { var edges: [String] = [] }
            let notes = Notes()
            let spy = TestLayout { placement in notes.edges = placement.edges.map { "\($0.source.id)\($0.destination.id)" } }
            _ = try Drawing(
                chain,
                TestDiagramStyle { configuration in configuration.vertices.filter { $0.id != AnyHashable("C") }.arranged(by: spy) }
            )
            #expect(notes.edges == ["AB"])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func edgesDrawOnlyInABackgroundOrOverlay() throws {
            let found = try Drawing(
                chain,
                TestDiagramStyle { configuration in
                    ZStack {
                        configuration.edges
                        HStack { configuration.vertices }
                    }
                }
            )
            #expect(found.edges.isEmpty && found.frames.count == 3)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aStyleCanChangeSingleEdges() throws {
            let one = TestDiagramStyle { configuration in
                configuration.vertices.arranged(by: .layered)
                    .graphBackground { proxy in
                        ForEach(configuration.edges) { edge in
                            if edge.source == AnyHashable("A") {
                                edge
                            } else {
                                proxy.line(of: edge)?.stroke(Picture.Paint.red.color, lineWidth: 4)
                            }
                        }
                    }
            }
            let found = try Drawing(chain, one)
            #expect(found.line("A", "B") != nil && found.line("B", "C") == nil)
            let (picture, frame) = (try #require(found.picture), try #require(found.frames["B"]))
            #expect(picture.paint(x: frame.midX, y: frame.minY - 5) == .black && picture.paint(x: frame.midX, y: frame.maxY + 5) == .red)
        }

        // MARK: - Changes to vertices

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aStyleCanAddViewsToAVertex() throws {
            func draw(isWhole: Bool) throws -> Drawing {
                try Drawing(
                    chain,
                    TestDiagramStyle { configuration in
                        configuration.vertices.arranged(by: .layered(layerSpacing: 30)) { vertex in
                            let stack = VStack(spacing: 0) {
                                vertex
                                Picture.Paint.green.color.frame(width: 60, height: 10)
                            }
                            if isWhole { stack.graphOutline(Rectangle()) } else { stack }
                        }
                        .graphOverlay { _ in configuration.edges }
                    }
                )
            }
            for isWhole in [false, true] {
                let found = try draw(isWhole: isWhole)
                // The layout makes space for everything.
                #expect(found.picture?.width == 60 && found.picture?.height == 150)
                #expect(found.frames["B"] == CGRect(x: 10, y: 60, width: 40, height: 20))
                // Lines connect the vertices themselves, or everything if the style says so.
                #expect(isClose(found.line("A", "B")?.point(at: 0), CGPoint(x: 30, y: isWhole ? 30 : 20)))
                #expect(isClose(found.line("A", "B")?.point(at: 1), CGPoint(x: 30, y: 60)))
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aStyleCanReplaceTheVertices() throws {
            let numbers = TestDiagramStyle { configuration in
                configuration.vertices.arranged(by: .layered(layerSpacing: 30)) { vertex in
                    box(vertex.incomingCount == 0 ? .red : .green, width: 30, height: 30)
                }
                .graphBackground { _ in configuration.edges }
            }
            let found = try Drawing(chain, numbers)
            #expect(found.picture?.bounds(of: .red) == CGRect(x: 0, y: 0, width: 30, height: 30))
            #expect(found.frames["B"] == CGRect(x: 0, y: 60, width: 30, height: 30))
            #expect(isClose(found.line("A", "B")?.point(at: 1), CGPoint(x: 15, y: 60)))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aVertexCountsMoreThanTheViewInItsPlace() throws {
            let style = TestDiagramStyle { configuration in
                configuration.vertices.arranged(by: .layered(layerSpacing: 30)) { _ in Color.clear.frame(width: 100, height: 20) }
                    .overlay(alignment: .topLeading) { VStack(spacing: 40) { configuration.vertices } }
                    .graphBackground { _ in configuration.edges }
            }
            let found = try Drawing([("A", "B")], style)
            #expect(found.frames == ["A": CGRect(x: 0, y: 0, width: 40, height: 20), "B": CGRect(x: 0, y: 60, width: 40, height: 20)])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesFollowAVertexThatMovesInAStack() throws {
            let shifted = TestDiagramStyle { configuration in
                VStack(spacing: 60) { ForEach(configuration.vertices) { $0.offset(x: $0.id == AnyHashable("B") ? 30 : 0) } }
                    .graphBackground { _ in configuration.edges }
            }
            let found = try Drawing([("A", "B")], shifted)
            #expect(found.frames["B"] == CGRect(x: 30, y: 80, width: 40, height: 20))
            #expect(isClose(found.line("A", "B")?.point(at: 1), CGPoint(x: 46.25, y: 80)))
        }

        // MARK: - Outlines

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func anyShapeCanBeAnOutline() throws {
            let places = ["A": CGPoint(x: 20, y: 20), "B": CGPoint(x: 120, y: 120)]
            func start(_ shape: some Shape) throws -> CGPoint? {
                let style = TestDiagramStyle { configuration in
                    configuration.vertices.arranged(by: .fixed(places)) { $0.graphOutline(shape) }.graphBackground { _ in configuration.edges }
                }
                let square = CGSize(width: 40, height: 40)
                return try Drawing([("A", "B")], style, sizes: ["A": square, "B": square]).line?.point(at: 0)
            }
            #expect(isClose(try start(Rectangle()), CGPoint(x: 40, y: 40), within: 0.01))
            let onCircle = 20 + 20 * CGFloat(0.5).squareRoot()
            #expect(isClose(try start(Circle()), CGPoint(x: onCircle, y: onCircle), within: 0.01))
            let onCorner = 40 - 10 * (1 - CGFloat(0.5).squareRoot())
            #expect(isClose(try start(RoundedRectangle(cornerRadius: 10, style: .circular)), CGPoint(x: onCorner, y: onCorner), within: 0.01))
            // A frame around nothing stops the line outside. A line that misses the shape stops at the frame of the vertex.
            #expect(
                isClose(
                    try start(Circle().stroke(lineWidth: 4)),
                    CGPoint(x: onCircle + 2 * CGFloat(0.5).squareRoot(), y: onCircle + 2 * CGFloat(0.5).squareRoot()),
                    within: 0.01
                )
            )
            #expect(isClose(try start(Rectangle().trim(from: 0, to: 0.2)), CGPoint(x: 40, y: 40), within: 0.01))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesCanEndAtAPartOfALabel() throws {
            var line: GraphLine?
            func note(_ configuration: GraphEdgeStyleConfiguration) -> GraphLine {
                line = configuration.line
                return configuration.line
            }
            _ = try Picture(
                of: GraphDiagram(InlineGraph(edges: [("A", "B")])) { _ in
                    HStack(spacing: 10) {
                        box(.red, width: 10, height: 10).graphOutline(Circle())
                        box(.blue)
                    }
                }
                .graphVertexStyle(.plain)
                .graphDiagramStyle(
                    TestDiagramStyle { configuration in VStack(spacing: 30) { configuration.vertices }.graphBackground { _ in configuration.edges } }
                )
                .graphEdgeStyle(TestEdgeStyle { note($0) })
            )
            #expect(isClose(line?.point(at: 0), CGPoint(x: 5, y: 15), within: 0.01) && isClose(line?.point(at: 1), CGPoint(x: 5, y: 55), within: 0.01))
        }

        /// All diagrams have a vertex A. Only the first inner one has round vertices, and only B says where its lines end.
        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aDiagramInALabelKeepsItsOutlinesToItself() throws {
            let graph = InlineGraph(edges: [("A", "B")])
            var lines: [CGFloat: GraphLine] = [:]
            func note(_ configuration: GraphEdgeStyleConfiguration, _ key: CGFloat) -> GraphLine {
                lines[key] = configuration.line
                return configuration.line
            }
            let row = TestDiagramStyle { configuration in
                HStack(spacing: 20) { ForEach(configuration.vertices) { $0.graphOutline(Circle()) } }.graphBackground { _ in configuration.edges }
            }
            let places = ["A": CGPoint(x: 50, y: 10), "B": CGPoint(x: 150, y: 80)]
            _ = try Picture(
                of: GraphDiagram(graph) { vertex in
                    if vertex == "A" {
                        GraphDiagram(graph) { _ in box(.red, width: 20, height: 20) }
                            .graphDiagramStyle(row).graphEdgeStyle(TestEdgeStyle { note($0, 1) })
                    } else {
                        HStack(spacing: 0) {
                            GraphDiagram(InlineGraph(vertices: ["A"], edges: [])) { _ in box(.red, width: 20, height: 20) }.graphDiagramStyle(row)
                            box(.blue).graphOutline(Rectangle())
                        }
                    }
                }
                .graphVertexStyle(.plain)
                .graphEdgeStyle(TestEdgeStyle { note($0, 2) })
                .graphDiagramStyle(.fixed(places))
            )
            #expect(isClose(lines[1]?.point(at: 0), CGPoint(x: 20, y: 10)) && isClose(lines[1]?.point(at: 1), CGPoint(x: 40, y: 10)))
            // The label of A is 60 by 20 points around 50, 10. The blue box in B is 40 by 20 points around 160, 80.
            #expect(isClose(lines[2]?.point(at: 0), CGPoint(x: 50 + 110.0 / 7, y: 20), within: 0.01))
            #expect(isClose(lines[2]?.point(at: 1), CGPoint(x: 160 - 110.0 / 7, y: 70), within: 0.01))
        }

        // MARK: - Styles in styles

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aStyleCanShowTheDiagramInTheNextStyle() throws {
            func framed(_ paint: Picture.Paint) -> some GraphDiagramStyle {
                TestDiagramStyle { configuration in configuration.content.padding(5).background(paint.color) }
            }
            let diagram = GraphDiagram(InlineGraph(edges: chain)) { _ in box(.blue) }.graphVertexStyle(.plain).graphEdgeStyle(TestEdgeStyle { _ in })
            // Two frames around a row. The style closest to the diagram is the outer one.
            let row = TestDiagramStyle { configuration in HStack(spacing: 0) { configuration.vertices } }
            let nested = try Picture(of: diagram.graphDiagramStyle(framed(.red)).graphDiagramStyle(framed(.green)).graphDiagramStyle(row))
            #expect((nested.width, nested.height) == (140, 40))
            #expect(nested.paint(x: 2, y: 2) == .red && nested.paint(x: 7, y: 7) == .green && nested.paint(x: 12, y: 12) == .blue)
            // Without another style, there are layers.
            let plain = try Picture(of: diagram.graphDiagramStyle(framed(.red)))
            #expect((plain.width, plain.height) == (50, 3 * 20 + 2 * 48 + 10))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aDiagramInALabelHasTheSameStyle() throws {
            let row = TestDiagramStyle { configuration in HStack(spacing: 0) { configuration.vertices } }
            let framed = TestDiagramStyle { configuration in configuration.content.padding(5) }
            let picture = try Picture(
                of: GraphDiagram(InlineGraph(vertices: [1], edges: [])) { _ in
                    GraphDiagram(InlineGraph(vertices: ["A", "B"], edges: [])) { _ in box(.blue) }
                }
                .graphVertexStyle(.plain).graphDiagramStyle(framed).graphDiagramStyle(row)
            )
            // Two boxes in a row, and a frame around each diagram.
            #expect((picture.width, picture.height) == (80 + 20, 20 + 20))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aDiagramStyleCanReadTheEnvironment() throws {
            struct Adaptive: GraphDiagramStyle {
                @Environment(\.isEnabled) private var isEnabled
                func makeBody(configuration: Configuration) -> some View {
                    if isEnabled { HStack(spacing: 0) { configuration.vertices } } else { VStack(spacing: 0) { configuration.vertices } }
                }
            }
            let diagram = GraphDiagram(InlineGraph(edges: chain)) { _ in box(.blue) }.graphVertexStyle(.plain).graphDiagramStyle(Adaptive())
            #expect(try Picture(of: diagram).width == 120)
            #expect(try Picture(of: diagram.disabled(true)).width == 40)
        }

        // MARK: - Actions

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func stylesCanCallTheActions() throws {
            var calls: [String] = []
            var actions: [String: () -> Void] = [:]
            func note(_ key: String, _ action: (() -> Void)?) -> Color {
                actions[key] = action
                return .clear
            }
            struct Spy: GraphVertexStyle {
                let note: (String, (() -> Void)?) -> Color
                func makeBody(configuration: Configuration) -> some View {
                    configuration.label
                    note("style of \(configuration.vertex)", configuration.action)
                }
            }
            let diagram = GraphDiagram(WeightedGraph<String, UInt> { ("A", "B", 7) }) { _ in box(.blue) }
            func draw(_ diagram: some View) throws {
                actions = [:]
                _ = try Picture(
                    of: diagram.graphVertexStyle(Spy(note: note))
                        .graphEdgeStyle(TestEdgeStyle { note("line to \($0.destination)", $0.action) })
                        .graphDiagramStyle(
                            TestDiagramStyle { configuration in
                                configuration.content
                                ForEach(configuration.vertices) { note("\($0.id)", $0.action) }
                                ForEach(configuration.edges) { note("\($0.source) to \($0.destination)", $0.action) }
                            }
                        )
                )
            }
            try draw(diagram)
            #expect(actions.isEmpty)
            try draw(diagram.vertexAction { calls.append("vertex \($0)") }.edgeAction { _ in calls.append("edge") })
            #expect(Set(actions.keys) == ["A", "B", "A to B", "line to B", "style of A", "style of B"])
            for key in actions.keys.sorted() { actions[key]?() }
            #expect(calls == ["vertex A", "edge", "vertex B", "edge", "vertex A", "vertex B"])
        }
    }
#endif
