#if canImport(SwiftUI)
    import Graphs
    import GraphsUI
    import SwiftUI
    import Testing

    @MainActor
    struct GraphDiagramTests {
        private func size(_ vertex: Int) -> CGSize { CGSize(width: 20 + 14 * (vertex % 4), height: 12 + 6 * (vertex % 3)) }

        private var sizes: [String: CGSize] { Dictionary(uniqueKeysWithValues: (0 ..< 8).map { ("\($0)", size($0)) }) }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        private func box(_ paint: Picture.Paint, width: CGFloat = 40, height: CGFloat = 20) -> some View {
            paint.color.frame(width: width, height: height)
        }

        private func isClose(_ a: CGFloat, _ b: CGFloat, within distance: CGFloat = 0.01) -> Bool { abs(a - b) <= distance }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func labelsHaveTheOrderAndSpacingOfTheLayeredDrawing() throws {
            for _ in 0 ..< 10 {
                let graph = InlineGraph(
                    vertices: 0 ..< 8,
                    edges: (0 ..< 12).map { _ in (Int.random(in: 0 ..< 8), Int.random(in: 0 ..< 8)) }.filter { $0 != $1 }
                )
                let drawing = graph.layeredDrawing(spacing: 30, layerSpacing: 1) { size($0).width }
                let found = try Drawing(graph, .layered(spacing: 30, layerSpacing: 50), sizes: sizes)
                var top: CGFloat = 0
                for layer in drawing.layers {
                    let height = layer.map { size($0).height }.max() ?? 0
                    for vertex in layer {
                        let frame = try #require(found.frames["\(vertex)"])
                        let center = try #require(drawing.positions[vertex])
                        #expect(frame.size == size(vertex))
                        #expect(isClose(frame.midX, center.x) && isClose(frame.midY, top + height / 2))
                    }
                    top += height + 50
                }
                let picture = try #require(found.picture)
                #expect(isClose(CGFloat(picture.width), drawing.width, within: 1) && isClose(CGFloat(picture.height), top - 50, within: 1))
                // The proxy reports the frames that are on the screen.
                for frame in found.frames.values { #expect(picture.paint(x: frame.midX, y: frame.midY) == .blue) }
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesRunBetweenLabelsAndNotThroughThem() throws {
            for _ in 0 ..< 20 {
                let graph = InlineGraph(vertices: 0 ..< 7, edges: (0 ..< 9).map { _ in (Int.random(in: 0 ..< 7), Int.random(in: 0 ..< 7)) }.filter { $0 != $1 })
                let frames = try Drawing(graph, .layered(spacing: 30, layerSpacing: 50), sizes: sizes).frames
                // The labels take space but show nothing, so any color inside them is a line.
                let picture = try Picture(
                    of: GraphDiagram(graph) {
                        Color.clear.frame(width: size($0).width, height: size($0).height)
                    }
                    .graphDiagramStyle(.layered(spacing: 30, layerSpacing: 50))
                    .graphVertexStyle(.plain)
                    .graphEdgeStyle(.line(Picture.Paint.black.color, stroke: StrokeStyle(lineWidth: 2, lineJoin: .round)))
                )
                for vertex in graph.vertices() {
                    let frame = try #require(frames["\(vertex)"])
                    let isCrossed = picture.contains(.black, in: frame.insetBy(dx: 2, dy: 2))
                    #expect(!isCrossed)
                    let above = CGRect(x: frame.minX, y: frame.minY - 6, width: frame.width, height: 5)
                    let below = CGRect(x: frame.minX, y: frame.maxY + 1, width: frame.width, height: 5)
                    let isLinked = graph.edges().contains { $0.source == vertex || $0.destination == vertex }
                    let isReached = picture.contains(.black, in: above) || picture.contains(.black, in: below)
                    #expect(isReached == isLinked)
                }
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func labelsCanHaveFixedPositions() throws {
            let places = ["Home": CGPoint(x: 30, y: 20), "Office": CGPoint(x: 130, y: 120)]
            let found = try Drawing(WeightedGraph<String, UInt> { ("Home", "Office", 12) }, .fixed(places))
            let picture = try #require(found.picture)
            #expect((picture.width, picture.height) == (150, 130))
            #expect(found.frames == ["Home": CGRect(x: 10, y: 10, width: 40, height: 20), "Office": CGRect(x: 110, y: 110, width: 40, height: 20)])
            #expect(picture.paint(x: 80, y: 70) == .black)
            // The line leaves through the bottom of the first label and enters through the top of the second.
            let bounds = try #require(found.line).path(in: .zero).boundingRect
            #expect(isClose(bounds.minY, 30) && isClose(bounds.maxY, 110))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test(arguments: [false, true])
        func edgesBetweenTheSameVerticesStayApart(isFixed: Bool) throws {
            let edges = [("A", "B"), ("A", "B"), ("B", "A")]
            let places = ["A": CGPoint(x: 40, y: 20), "B": CGPoint(x: 40, y: 100)]
            let found = isFixed ? try Drawing(edges, .fixed(places)) : try Drawing(edges)
            #expect(Set(found.edges.map { ($0.line.midpoint.x * 10).rounded() }).count == 3)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test(arguments: [false, true])
        func aLoopIsVisibleNextToItsLabel(isFixed: Bool) throws {
            let edges = [("A", "A"), ("A", "A"), ("A", "B")]
            let places = ["A": CGPoint(x: 40, y: 10), "B": CGPoint(x: 40, y: 80)]
            let found = isFixed ? try Drawing(edges, .fixed(places)) : try Drawing(edges)
            let (picture, label) = (try #require(found.picture), try #require(found.frames["A"]))
            let loops = found.edges.filter(\.isLoop).map { $0.line.path(in: .zero).boundingRect }
            #expect(!loops.isEmpty)
            for loop in loops {
                #expect(loop.width > 10)
                #expect(loop.minX >= label.maxX - 0.01)
                #expect(loop.minY >= label.minY && loop.maxY <= label.maxY)
                #expect(loop.maxX < CGFloat(picture.width))
            }
            #expect(Set(loops.map { $0.maxX.rounded() }).count == 2)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func onlyDirectedEdgesHaveArrowheads() throws {
            let graph = WeightedGraph<String, UInt> { ("A", "B", 1) }
            let directed = try #require(Drawing(graph).edges.last)
            #expect(directed.isDirected && directed.line.arrowhead(at: .destination) != nil && directed.line.arrowhead(at: .source) == nil)
            let undirected = try #require(Drawing(graph.undirected()).edges.last)
            #expect(!undirected.isDirected && undirected.line.arrowhead(at: .destination) == nil)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLabelCanConsistOfSeveralViews() throws {
            let picture = try Picture(
                of: GraphDiagram(InlineGraph(edges: [("A", "B")])) { vertex in
                    box(.red)
                    if vertex == "A" { box(.blue, width: 10, height: 10) }
                }
                .graphDiagramStyle(.layered(layerSpacing: 40))
                .graphVertexStyle(.plain)
            )
            #expect((picture.width, picture.height) == (40, 80))
            #expect(picture.bounds(of: .blue) == CGRect(x: 15, y: 5, width: 10, height: 10))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func theDiagramFollowsItsGraphAndLabels() throws {
            func diagram(_ edges: [(source: Int, destination: Int)], height: CGFloat) -> some View {
                GraphDiagram(InlineGraph(edges: edges)) { _ in box(.red, height: height) }
                    .graphDiagramStyle(.layered(layerSpacing: 30))
                    .graphVertexStyle(.plain)
            }
            let renderer = ImageRenderer(content: diagram([(1, 2)], height: 20))
            #expect(try Picture(renderer).height == 70)
            renderer.content = diagram([(1, 2)], height: 30)
            #expect(try Picture(renderer).height == 90)
            renderer.content = diagram([(1, 2), (2, 3)], height: 30)
            #expect(try Picture(renderer).height == 150)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLineCanTurnIntoAnother() throws {
            // The line from 1 to 4 is straight in one diagram and bends around other vertices in the next.
            let edges = [("1", "4"), ("1", "2"), ("2", "3"), ("3", "4"), ("1", "5"), ("5", "6"), ("6", "4")]
            let short = try #require(Drawing(Array(edges.prefix(1))).line("1", "4"))
            let long = try #require(Drawing(edges).line("1", "4"))
            for (from, to) in [(short, long), (long, short)] {
                var line = from
                var step = to.animatableData - from.animatableData
                step.scale(by: 0.5)
                line.animatableData = from.animatableData + step
                #expect(isClose(line.point(at: 1).y, (from.point(at: 1).y + to.point(at: 1).y) / 2))
                line.animatableData += step
                #expect(isClose(line.length, to.length, within: 0.1))
                #expect(isClose(line.midpoint.x, to.midpoint.x, within: 0.1))
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aGraphOfNamesNeedsNoLabels() throws {
            let picture = try Picture(of: GraphDiagram(InlineGraph(edges: [("App", "Core")])))
            #expect(picture.width > 30 && picture.height > 60)
            #expect(try Picture(of: GraphDiagram(InlineGraph(edges: [("App", "A long name")]))).width > picture.width)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func anEmptyGraphTakesNoSpace() throws {
            let empty = InlineGraph<String, SimpleEdge<String>>()
            let picture = try Picture(
                of: VStack(spacing: 0) {
                    box(.red)
                    GraphDiagram(empty)
                    GraphDiagram(empty).graphDiagramStyle(.fixed([:] as [String: CGPoint]))
                    GraphDiagram(empty).graphDiagramStyle(.circular())
                }
            )
            #expect((picture.width, picture.height) == (40, 20))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLabelCanContainADiagram() throws {
            let inner = InlineGraph(edges: [("x", "y"), ("y", "z")])
            var outer: [String: CGRect] = [:]
            func note(_ proxy: GraphProxy) -> Color {
                outer = ["A", "B", "x"].reduce(into: [:]) { $0[$1] = proxy.frame(of: $1) }
                return .clear
            }
            let picture = try Picture(
                of: GraphDiagram(InlineGraph(edges: [("A", "B")])) { vertex in
                    if vertex == "A" {
                        GraphDiagram(inner) { _ in box(.red, width: 10, height: 10) }.graphDiagramStyle(.layered(layerSpacing: 10))
                    } else {
                        box(.blue)
                    }
                }
                .graphDiagramStyle(.layered(layerSpacing: 40))
                .graphVertexStyle(.plain)
                .graphOverlay { note($0) }
            )
            #expect((picture.width, picture.height) == (40, 50 + 40 + 20))
            #expect(outer == ["A": CGRect(x: 15, y: 0, width: 10, height: 50), "B": CGRect(x: 0, y: 90, width: 40, height: 20)])
        }
    }
#endif
