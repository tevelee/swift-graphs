#if canImport(SwiftUI)
    import Graphs
    import GraphsUI
    import SwiftUI
    import Testing

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct Tile: GraphVertexStyle {
        var paint = Picture.Paint.red
        @Environment(\.isEnabled) private var isEnabled

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .padding(5)
                .background(isEnabled ? paint.color : Picture.Paint.black.color)
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct Dot: GraphVertexStyle {
        func makeBody(configuration _: Configuration) -> some View {
            Picture.Paint.green.color.clipShape(Circle()).frame(width: 40, height: 40).graphOutline(Circle())
        }
    }

    /// A whole look: tiles, blue lines in front of them, a black first layer and a black frame.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct Look: GraphDiagramStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.content
                .graphVertexStyle(Tile())
                .graphEdgeStyle(.line(Picture.Paint.blue.color, stroke: StrokeStyle(lineWidth: 4), arrowhead: nil))
                .graphBackground { proxy in
                    if let layer = proxy.areas.first {
                        Picture.Paint.black.color.frame(width: layer.width + 20, height: layer.height).position(x: layer.midX, y: layer.midY)
                    }
                }
                .padding(10)
        }
    }

    @MainActor
    struct StyleTests {
        private let pair = InlineGraph(edges: [("A", "B")])

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        private func box(_ paint: Picture.Paint, width: CGFloat = 40, height: CGFloat = 20) -> some View {
            paint.color.frame(width: width, height: height)
        }

        // MARK: - Vertices

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aVertexStyleWrapsTheLabel() throws {
            let diagram = GraphDiagram(pair) { _ in box(.blue) }.graphDiagramStyle(.layered(layerSpacing: 40))
            // The style can sit on any view around the diagram, like a button style.
            let picture = try Picture(of: VStack { diagram }.graphVertexStyle(Tile()))
            #expect((picture.width, picture.height) == (50, 30 + 40 + 30))
            #expect(picture.paint(x: 2, y: 2) == .red)
            #expect(picture.paint(x: 25, y: 15) == .blue)
            // A style can read the environment.
            #expect(try Picture(of: diagram.graphVertexStyle(Tile()).disabled(true)).paint(x: 2, y: 2) == .black)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theInnermostStyleWins() throws {
            let diagram = GraphDiagram(pair) { _ in box(.blue) }
            #expect(try Picture(of: diagram.graphVertexStyle(Tile(paint: .green)).graphVertexStyle(Tile())).paint(x: 2, y: 2) == .green)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func eachVertexCanHaveItsOwnStyle() throws {
            let picture = try Picture(
                of: GraphDiagram(pair) { _ in box(.blue) }
                    .graphVertexStyle { Tile(paint: $0 == "A" ? .green : .black) }
                    .graphDiagramStyle(.layered(layerSpacing: 40))
                    .graphVertexStyle(Tile())
            )
            #expect(picture.paint(x: 2, y: 2) == .green)
            #expect(picture.paint(x: 2, y: 72) == .black)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aVertexStyleKnowsItsVertex() throws {
            final class Notes { var all: [String: [Int]] = [:] }
            struct Spy: GraphVertexStyle {
                let notes: Notes
                func makeBody(configuration: Configuration) -> some View {
                    if let name = configuration.vertex.base as? String { notes.all[name] = [configuration.incomingCount, configuration.outgoingCount] }
                    return configuration.label
                }
            }
            let notes = Notes()
            _ = try Picture(of: GraphDiagram(InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "C")])).graphVertexStyle(Spy(notes: notes)))
            #expect(notes.all == ["A": [0, 2], "B": [1, 1], "C": [2, 0]])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesEndAtTheOutlineOfTheStyle() throws {
            let places = ["A": CGPoint(x: 20, y: 20), "B": CGPoint(x: 120, y: 120)]
            var starts: [CGPoint] = []
            func note(_ configuration: GraphEdgeStyleConfiguration) -> GraphLine {
                starts.append(configuration.line.point(at: 0))
                return configuration.line
            }
            _ = try Picture(
                of: GraphDiagram(pair)
                    .graphDiagramStyle(.fixed(places))
                    .graphVertexStyle(Dot())
                    .graphEdgeStyle(TestEdgeStyle { note($0).stroke() })
            )
            let onCircle = 20 + 20 * CGFloat(0.5).squareRoot()
            let start = try #require(starts.last)
            #expect(abs(start.x - onCircle) < 0.01 && abs(start.y - onCircle) < 0.01)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theBuiltInVertexStylesTakeColorsAndShapes() throws {
            func picture(_ style: some GraphVertexStyle) throws -> Picture {
                try Picture(of: GraphDiagram(InlineGraph(vertices: ["A"], edges: [])) { _ in Color.clear.frame(width: 40, height: 20) }.graphVertexStyle(style))
            }
            let plain = try picture(.plain)
            #expect((plain.width, plain.height) == (40, 20))
            let bordered = try picture(.bordered(Picture.Paint.red.color, lineWidth: 4, in: Rectangle()))
            #expect(bordered.paint(x: 1, y: 1) == .red && bordered.paint(x: 30, y: 16) == nil)
            #expect(bordered.width > 40 && bordered.height > 20)
            let filled = try picture(.filled(Picture.Paint.red.color, in: Capsule()))
            #expect(filled.paint(x: 1, y: 1) == nil && filled.paint(x: 30, y: 16) == .red)
            let circle = try picture(.circle(Picture.Paint.red.color))
            #expect(circle.width == circle.height)
            #expect(circle.paint(x: 1, y: 1) == nil && circle.paint(x: CGFloat(circle.width) / 2, y: 2) == .red)
        }

        // MARK: - Edges

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func anEdgeStyleDrawsTheLineAndTheLabel() throws {
            let roads = WeightedGraph<String, UInt> { ("A", "B", 7) }
            let picture = try Picture(
                of: GraphDiagram(roads) { _ in
                    box(.blue)
                } edge: { road in
                    box(.green, width: CGFloat(roads[road]) * 2, height: 6)
                }
                .graphDiagramStyle(.layered(layerSpacing: 60))
                .graphVertexStyle(.plain)
                .graphEdgeStyle(
                    TestEdgeStyle { configuration in
                        configuration.line.stroke(Picture.Paint.red.color, lineWidth: 4)
                        configuration.label?.position(configuration.line.point(at: 0.25))
                    }
                )
            )
            #expect(picture.bounds(of: .green)?.width == 14)
            #expect(picture.paint(x: 20, y: 35) == .green)
            #expect(picture.paint(x: 20, y: 50) == .red)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theLineStyleShowsTheLabelInTheMiddle() throws {
            let diagram = GraphDiagram(pair) { _ in
                box(.blue)
            } edge: { _ in
                box(.green, width: 12, height: 6)
            }
            .graphDiagramStyle(.layered(layerSpacing: 60))
            let picture = try Picture(of: diagram.graphVertexStyle(.plain))
            #expect(picture.bounds(of: .green) == CGRect(x: 14, y: 47, width: 12, height: 6))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theLineStyleHasNoArrowheadsInAnUndirectedGraph() throws {
            func lineWidth<Graph>(_ graph: Graph) throws -> CGFloat?
            where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
                let diagram = GraphDiagram(graph) { _ in box(.blue) }
                return try Picture(
                    of: diagram.graphVertexStyle(.plain).graphEdgeStyle(.line(Picture.Paint.red.color, stroke: .init(lineWidth: 2), arrowhead: .triangle()))
                ).bounds(of: .red)?.width
            }
            let graph = WeightedGraph<String, UInt> { ("A", "B", 1) }
            let (directed, undirected) = (try lineWidth(graph), try lineWidth(graph.undirected()))
            #expect(directed ?? 0 > 5)
            #expect(undirected == 2)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theLabelOnALineTakesTheBackgroundStyle() throws {
            let diagram = GraphDiagram(pair) { _ in
                box(.blue)
            } edge: { _ in
                box(.green, width: 12, height: 6)
            }
            .graphDiagramStyle(.layered(layerSpacing: 60))
            let picture = try Picture(of: diagram.graphVertexStyle(.plain).backgroundStyle(Picture.Paint.red.color))
            #expect(picture.bounds(of: .red) == CGRect(x: 12, y: 45, width: 16, height: 10))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func anEdgeStyleKnowsItsEdge() throws {
            let found = try Drawing([("A", "B"), ("B", "C"), ("C", "A"), ("C", "C")])
            #expect(found.edge("A", "B")?.isReversed == false && found.edge("A", "B")?.isLoop == false)
            #expect(found.edge("C", "A")?.isReversed == true)
            #expect(found.edge("C", "C")?.isLoop == true)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func eachEdgeCanHaveItsOwnStyle() throws {
            let graph = InlineGraph(edges: [("A", "B"), ("A", "C")])
            let route: Set<String> = ["C"]
            let picture = try Picture(
                of: GraphDiagram(graph) { _ in box(.blue) }
                    .graphEdgeStyle { edge in
                        .line(route.contains(edge.destination) ? Picture.Paint.green.color : Picture.Paint.red.color, stroke: .init(lineWidth: 3))
                    }
                    .graphVertexStyle(.plain)
            )
            let (green, red) = (try #require(picture.bounds(of: .green)), try #require(picture.bounds(of: .red)))
            // The lines share their start, and lead to different sides.
            #expect(green.maxX > red.maxX + 10 && green.minX > red.minX + 10)
        }

        // MARK: - Diagrams

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aDiagramStyleBundlesALook() throws {
            let picture = try Picture(
                of: GraphDiagram(pair) { _ in box(.green) }.graphDiagramStyle(Look()).graphDiagramStyle(.layered(layerSpacing: 40))
            )
            #expect((picture.width, picture.height) == (70, 120))
            #expect(picture.paint(x: 5, y: 25) == .black)
            #expect(picture.paint(x: 12, y: 12) == .red)
            #expect(picture.paint(x: 35, y: 25) == .green)
            #expect(picture.paint(x: 35, y: 60) == .blue)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesCanBeInFrontOfTheLabels() throws {
            // The line from A to C passes B.
            let graph = InlineGraph(edges: [("A", "B"), ("B", "C"), ("A", "C")])
            let diagram = GraphDiagram(graph) { _ in box(.blue) }
                .graphVertexStyle(.plain).graphEdgeStyle(.line(Picture.Paint.black.color, stroke: .init(lineWidth: 4)))
            let behind = TestDiagramStyle { configuration in HStack(spacing: 20) { configuration.vertices }.graphBackground { _ in configuration.edges } }
            let inFront = TestDiagramStyle { configuration in HStack(spacing: 20) { configuration.vertices }.graphOverlay { _ in configuration.edges } }
            #expect(try Picture(of: diagram.graphDiagramStyle(behind)).paint(x: 80, y: 10) == .blue)
            #expect(try Picture(of: diagram.graphDiagramStyle(inFront)).paint(x: 80, y: 10) == .black)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func viewsCanGoBehindAndInFront() throws {
            let graph = InlineGraph(edges: [("A", "B"), ("A", "C")])
            // The padding lies between the diagram and the views that refer to it.
            let picture = try Picture(
                of: GraphDiagram(graph) { _ in box(.blue) }.graphDiagramStyle(.layered(spacing: 20, layerSpacing: 40))
                    .graphVertexStyle(.plain)
                    .graphEdgeStyle(TestEdgeStyle { _ in EmptyView() })
                    .padding(10)
                    .graphBackground { proxy in
                        if let group = proxy.frame(around: ["B", "C"], padding: 4) {
                            box(.green, width: group.width, height: group.height).position(x: group.midX, y: group.midY)
                        }
                    }
                    .graphOverlay { proxy in
                        if let frame = proxy.frame(of: "A") { box(.black, width: 6, height: 6).position(x: frame.midX, y: frame.midY) }
                    }
            )
            #expect(picture.bounds(of: .green) == CGRect(x: 6, y: 66, width: 108, height: 28))
            #expect(picture.bounds(of: .black) == CGRect(x: 57, y: 17, width: 6, height: 6))
            #expect(picture.paint(x: 12, y: 80) == .blue)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func positionsFollowTheScaleOfTheDiagram() throws {
            var frames: [CGRect?] = []
            func note(_ proxy: GraphProxy) -> Color {
                frames = [proxy.frame(of: "A"), proxy.frame(of: "B"), proxy.frame(of: "missing"), proxy.areas.last, proxy.frame]
                return .clear
            }
            _ = try Picture(
                of: GraphDiagram(pair) { _ in box(.blue) }.graphDiagramStyle(.layered(layerSpacing: 40))
                    .graphVertexStyle(.plain)
                    .scaleEffect(0.5, anchor: .topLeading)
                    .graphOverlay { note($0) }
            )
            let second = CGRect(x: 0, y: 30, width: 20, height: 10)
            #expect(frames == [CGRect(x: 0, y: 0, width: 20, height: 10), second, nil, second, CGRect(x: 0, y: 0, width: 20, height: 40)])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theReadingDirectionReachesYourViews() throws {
            struct Direction: View {
                @Environment(\.layoutDirection) private var direction
                var body: some View { (direction == .rightToLeft ? Picture.Paint.red : .green).color.frame(width: 10, height: 10) }
            }
            let picture = try Picture(
                of: GraphDiagram(InlineGraph(edges: [("A", "B"), ("A", "C")])) { _ in
                    Direction()
                } edge: { _ in
                    Direction()
                }
                .environment(\.layoutDirection, .rightToLeft)
            )
            #expect(picture.bounds(of: .red) != nil && picture.bounds(of: .green) == nil)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test(arguments: [LayoutDirection.leftToRight, .rightToLeft])
        func linesAndLabelsMatchInEveryReadingDirection(direction: LayoutDirection) throws {
            var line: GraphLine?
            func note(_ configuration: GraphEdgeStyleConfiguration) -> GraphLine {
                line = configuration.line
                return configuration.line
            }
            // The columns are of different width, so that nothing is symmetric.
            let picture = try Picture(
                of: GraphDiagram(pair) {
                    box(.blue, width: $0 == "A" ? 20 : 80)
                } edge: { _ in
                    box(.red, width: 8, height: 8)
                }
                .graphVertexStyle(.plain)
                .graphEdgeStyle(
                    TestEdgeStyle { configuration in
                        note(configuration).stroke(Picture.Paint.black.color, lineWidth: 4)
                        configuration.label?.position(configuration.line.midpoint)
                    }
                )
                .graphDiagramStyle(
                    TestDiagramStyle { configuration in
                        VStack(alignment: .leading, spacing: 40) { configuration.vertices }.graphBackground { _ in configuration.edges }
                    }
                )
                .graphOverlay { proxy in
                    if let frame = proxy.frame(of: "A") { box(.green, width: 6, height: 6).position(x: frame.midX, y: frame.midY) }
                }
                .environment(\.layoutDirection, direction)
            )
            let start: CGFloat = direction == .leftToRight ? 10 : 70
            #expect(picture.bounds(of: .green) == CGRect(x: start - 3, y: 7, width: 6, height: 6))
            let (middle, early) = (try #require(line?.midpoint), try #require(line?.point(at: 0.1)))
            #expect(picture.paint(x: middle.x, y: middle.y) == .red && picture.paint(x: early.x, y: early.y) == .black)
        }
    }
#endif
