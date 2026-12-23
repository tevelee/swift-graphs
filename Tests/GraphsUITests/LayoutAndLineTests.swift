#if canImport(SwiftUI)
    import Graphs
    import GraphsUI
    import SwiftUI
    import Testing

    @MainActor
    struct LayoutAndLineTests {
        private func isClose(_ a: CGPoint?, _ b: CGPoint, within distance: CGFloat = 0.5) -> Bool {
            a.map { hypot($0.x - b.x, $0.y - b.y) <= distance } ?? false
        }

        // MARK: - Layouts

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func layersCanPointInEveryDirection() throws {
            func frames(_ edge: Edge, _ direction: LayoutDirection = .leftToRight) throws -> [String: CGRect] {
                let found = try Drawing([("A", "B")], .layered(toward: edge, layerSpacing: 30), direction: direction)
                let blue = try #require(found.picture?.bounds(of: .blue))
                #expect(blue == found.frames.values.reduce(CGRect.null) { $0.union($1) })
                return found.frames
            }
            let (first, below, beside) = (CGPoint.zero, CGPoint(x: 0, y: 50), CGPoint(x: 70, y: 0))
            #expect(try frames(.bottom).mapValues(\.origin) == ["A": first, "B": below])
            #expect(try frames(.top).mapValues(\.origin) == ["A": below, "B": first])
            #expect(try frames(.trailing).mapValues(\.origin) == ["A": first, "B": beside])
            #expect(try frames(.leading).mapValues(\.origin) == ["A": beside, "B": first])
            // In Arabic, the trailing edge is on the left.
            #expect(try frames(.trailing, .rightToLeft).mapValues(\.origin) == ["A": beside, "B": first])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func labelsCanAlignInTheirLayer() throws {
            let sizes = ["B": CGSize(width: 40, height: 60)]
            func height(_ alignment: LayeredGraphLayout.Alignment) throws -> CGFloat? {
                let found = try Drawing([("A", "B"), ("A", "C")], .layered(layerSpacing: 30, alignment: alignment), sizes: sizes)
                // Each layer is only as high as its highest label.
                #expect(found.picture?.height == 20 + 30 + 60)
                return found.frames["C"]?.minY
            }
            #expect(try height(.start) == 50)
            #expect(try height(.center) == 70)
            #expect(try height(.end) == 90)
            #expect(try height(.init(position: 0.25)) == 60)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesCanSpreadAlongALabel() throws {
            let edges = [("A", "B"), ("A", "C"), ("A", "D"), ("B", "E"), ("C", "E"), ("D", "E")]
            func ends(spreadsLines: Bool) throws -> (starts: Set<CGFloat>, ends: [CGFloat]) {
                let found = try Drawing(
                    edges,
                    .layered(spreadsLines: spreadsLines),
                    sizes: ["A": CGSize(width: 80, height: 20), "E": CGSize(width: 80, height: 20)]
                )
                let order = ["B", "C", "D"].sorted { (found.frames[$0]?.minX ?? 0) < (found.frames[$1]?.minX ?? 0) }
                let starts = Set(["B", "C", "D"].compactMap { found.line("A", $0)?.point(at: 0).x })
                return (starts, order.compactMap { found.line($0, "E")?.point(at: 1).x })
            }
            #expect(try ends(spreadsLines: false).starts.count == 1)
            let spread = try ends(spreadsLines: true)
            #expect(spread.starts.count == 3)
            // The ends have the order of the labels they come from, so that the lines do not cross.
            #expect(spread.ends == spread.ends.sorted() && Set(spread.ends).count == 3)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func labelsCanFormACircle() throws {
            let names = (0 ..< 9).map(String.init)
            let found = try Drawing(names.dropFirst().map { ("0", $0) } + [("1", "2")], .circular(spacing: 10))
            let frames = try names.map { try #require(found.frames[$0]) }
            let picture = try #require(found.picture)
            let bounds = CGRect(x: -0.5, y: -0.5, width: CGFloat(picture.width) + 1, height: CGFloat(picture.height) + 1)
            for (index, frame) in frames.enumerated() {
                #expect(!frames[..<index].contains { $0.insetBy(dx: -2, dy: -2).intersects(frame) })
                #expect(bounds.contains(frame))
            }
            // The first label is at the top. All have the same distance from the center.
            #expect(frames[0].minY == frames.map(\.minY).min())
            let center = CGPoint(x: frames.map(\.midX).reduce(0, +) / 9, y: frames.map(\.midY).reduce(0, +) / 9)
            let distances = frames.map { hypot($0.midX - center.x, $0.midY - center.y) }
            #expect((distances.max() ?? 0) - (distances.min() ?? 0) < 0.01)
            #expect(try Drawing([("A", "A")], .circular()).frames["A"]?.origin == .zero)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLayoutCanBeYourOwn() throws {
            let stairs = TestLayout { placement in
                var corner = CGPoint.zero
                for vertex in placement.vertices {
                    placement.place(vertex, at: CGPoint(x: corner.x + vertex.size.width / 2, y: corner.y + vertex.size.height / 2))
                    corner = CGPoint(x: corner.x + vertex.size.width + 20, y: corner.y + vertex.size.height + 20)
                }
                for edge in placement.edges where edge.source.id == AnyHashable("A") && edge.destination.id == AnyHashable("C") {
                    placement.route(edge, along: GraphRoute(through: [CGPoint(x: 20, y: 90)]))
                }
            }
            let found = try Drawing([("A", "B"), ("B", "C"), ("A", "C")], .arranged(by: stairs), sizes: ["B": CGSize(width: 60, height: 20)])
            #expect(found.frames["B"] == CGRect(x: 60, y: 40, width: 60, height: 20))
            #expect(found.frames["C"] == CGRect(x: 140, y: 80, width: 40, height: 20))
            #expect(found.picture?.width == 180 && found.picture?.height == 100)
            // The line goes straight down to the bend, and then right.
            let line = try #require(found.line("A", "C")?.routing(.straight))
            #expect(isClose(line.point(at: 0), CGPoint(x: 20, y: 20)))
            #expect(isClose(line.point(at: 1), CGPoint(x: 140, y: 90)))
            #expect(isClose(line.point(at: 70 / 190), CGPoint(x: 20, y: 90), within: 2))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aRouteChoosesTheSidesOfTheVertices() throws {
            let sides = TestLayout { placement in
                for (index, vertex) in placement.vertices.enumerated() { placement.place(vertex, at: CGPoint(x: 20 + 100 * index, y: 10 + 100 * index)) }
                for edge in placement.edges {
                    placement.route(edge, along: GraphRoute(from: .init(side: .bottom, offset: 5, length: 40), to: .init(side: .leading, offset: -3)))
                }
            }
            let line = try #require(Drawing([("A", "B")], .arranged(by: sides)).line)
            #expect(isClose(line.point(at: 0), CGPoint(x: 25, y: 20)) && isClose(line.point(at: 1), CGPoint(x: 100, y: 107)))
            #expect(abs(line.angle(at: 0).degrees - 90) < 1 && abs(line.angle(at: 1).degrees) < 1)
            // The line is straight for 40 points from the middle, 30 of them outside the vertex.
            #expect(isClose(line.point(at: 29 / line.length), CGPoint(x: 25, y: 49), within: 0.1))
            // One corner is enough.
            let steps = line.routing(.stepped(cornerRadius: 0))
            #expect(abs(steps.length - 87 - 75) < 0.01)
            #expect(isClose(steps.point(at: 86 / steps.length), CGPoint(x: 25, y: 106), within: 0.1))
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLayoutKnowsWhichEdgesShareTheirSpace() throws {
            final class Notes: @unchecked Sendable { var all: [String] = [] }
            let notes = Notes()
            let spy = TestLayout { placement in
                notes.all = placement.edges.map { "\($0.source.id)\($0.destination.id) \($0.parallelIndex) of \($0.parallelCount)" }
                notes.all += placement.vertices.filter { placement.position(of: $0) == nil }.map { "\($0.id) at \($0.index)" }
                notes.all.append(placement.vertex("C").map { "\($0.size.width)" } ?? "none")
                notes.all.append(placement.vertex("missing") == nil ? "none" : "one")
            }
            _ = try Drawing([("A", "B"), ("C", "C"), ("B", "A"), ("B", "C")], .arranged(by: spy))
            #expect(notes.all == ["AB 0 of 2", "BA 1 of 2", "BC 0 of 1", "CC 0 of 1", "A at 0", "B at 1", "C at 2", "40.0", "none"])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLayoutKnowsTheReadingDirectionAndMarksAreas() throws {
            let row = TestLayout { placement in
                let isMirrored = placement.layoutDirection == .rightToLeft
                for (index, vertex) in placement.vertices.enumerated() {
                    placement.place(vertex, at: CGPoint(x: isMirrored ? 180 - 60 * index : 20 + 60 * index, y: 20))
                }
                placement.size = CGSize(width: 200, height: 40)
                placement.areas = [CGRect(x: 0, y: 0, width: 200, height: 40)]
            }
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                var areas: [CGRect] = []
                func note(_ proxy: GraphProxy) -> Color {
                    areas = proxy.areas
                    return .clear
                }
                let picture = try Picture(
                    of: GraphDiagram(InlineGraph(edges: [("A", "B")])) { vertex in
                        (vertex == "A" ? Picture.Paint.red : .blue).color.frame(width: 40, height: 20)
                    }
                    .graphVertexStyle(.plain)
                    .graphDiagramStyle(.arranged(by: row))
                    .padding(5)
                    .graphOverlay { note($0) }
                    .environment(\.layoutDirection, direction)
                )
                #expect((picture.width, picture.height) == (210, 50))
                #expect(areas == [CGRect(x: 5, y: 5, width: 200, height: 40)])
                let isMirrored = direction == .rightToLeft
                #expect(picture.bounds(of: .red) == CGRect(x: isMirrored ? 165 : 5, y: 15, width: 40, height: 20))
                #expect(picture.bounds(of: .blue) == CGRect(x: isMirrored ? 105 : 65, y: 15, width: 40, height: 20))
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func longLinesDoNotWiggle() throws {
            let edges = [
                ("App", "Profile"), ("App", "Feed"), ("App", "Settings"), ("Profile", "Images"), ("Profile", "Network"), ("Feed", "Player"),
                ("Feed", "Network"), ("Player", "Images"), ("Images", "Storage"), ("Settings", "Storage"), ("Network", "Core"), ("Storage", "Core"),
                ("App", "Core"),
            ]
            let sizes = Dictionary(uniqueKeysWithValues: Set(edges.flatMap { [$0, $1] }).map { ($0, CGSize(width: 9 * $0.count + 20, height: 20)) })
            for (source, destination) in edges {
                let line = try #require(Drawing(edges, sizes: sizes).line(source, destination)).routing(.stepped(cornerRadius: 0)).arrowhead(nil)
                var (steps, last) = ([CGFloat](), CGPoint.zero)
                line.path(in: .zero).forEach { element in
                    switch element {
                        case .move(let point): last = point
                        case .curve(let point, _, _), .line(let point), .quadCurve(let point, _):
                            if abs(point.x - last.x) > 0.001 { steps.append(abs(point.x - last.x)) }
                            last = point
                        case .closeSubpath: break
                    }
                }
                // A step to the side goes around something. A tiny one would be a flaw.
                #expect(steps.allSatisfy { $0 >= 3 }, "\(source) to \(destination): \(steps)")
            }
        }

        // MARK: - Lines

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLineCanTakeSeveralRoutes() throws {
            let line = try #require(Drawing([("A", "B"), ("A", "C")], .layered(spacing: 40, layerSpacing: 60)).line("A", "B"))
            let (start, end) = (line.point(at: 0), line.point(at: 1))
            #expect(abs(start.x - end.x) > 30)
            for line in [
                line.routing(.curved), line.routing(.straight), line.routing(.stepped(cornerRadius: 6)), line.routing(.stepped()),
                line.routing(.arc(bend: 0.3)),
            ] {
                #expect(isClose(line.point(at: 0), start) && isClose(line.point(at: 1), end))
            }
            // The curve and the steps leave the label at a right angle. A straight line does not.
            #expect(abs(line.angle(at: 0).degrees - 90) < 1)
            #expect(abs(line.routing(.stepped()).angle(at: 0).degrees - 90) < 1)
            #expect(abs(line.routing(.straight).angle(at: 0).degrees - 90) > 20)
            // The steps are 60 points down and the rest to the side.
            #expect(abs(line.routing(.stepped(cornerRadius: 0)).length - 60 - abs(start.x - end.x)) < 0.01)
            #expect(line.routing(.stepped(cornerRadius: 10)).length < line.routing(.stepped(cornerRadius: 0)).length)
            #expect(abs(line.routing(.straight).length - hypot(start.x - end.x, 60)) < 0.01)
            // An arc is farthest from the straight line in the middle, by a share of its length.
            let middle = line.routing(.arc(bend: 0.25)).midpoint
            let distance = hypot(middle.x - (start.x + end.x) / 2, middle.y - (start.y + end.y) / 2)
            #expect(abs(distance - 0.25 * hypot(start.x - end.x, 60)) < 0.5)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func pointsAndAnglesFollowTheLine() throws {
            let places = ["A": CGPoint(x: 20, y: 10), "B": CGPoint(x: 160, y: 10)]
            let line = try #require(Drawing([("A", "B")], .fixed(places)).line("A", "B"))
            #expect(line.length == 100)
            #expect(isClose(line.point(at: 0.25), CGPoint(x: 65, y: 10), within: 0.01))
            #expect(isClose(line.midpoint, CGPoint(x: 90, y: 10), within: 0.01))
            #expect(isClose(line.point(at: 7), CGPoint(x: 140, y: 10), within: 0.01))
            #expect(abs(line.angle(at: 0.5).degrees) < 0.01)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func arrowheadsCanBeAnything() throws {
            let places = ["A": CGPoint(x: 20, y: 30), "B": CGPoint(x: 160, y: 30)]
            let line = try #require(Drawing([("A", "B")], .fixed(places)).line("A", "B"))
            func bounds(_ line: GraphLine) -> CGRect { line.path(in: .zero).boundingRect }
            #expect(bounds(line.arrowhead(nil)).height < 0.01)
            #expect(abs(bounds(line.arrowhead(.triangle(length: 12, width: 14))).height - 14) < 0.01)
            #expect(abs(bounds(line.arrowhead(.diamond(length: 12, width: 6))).height - 6) < 0.01)
            #expect(abs(bounds(line.arrowhead(.circle(diameter: 10))).height - 10) < 0.01)
            #expect(abs(bounds(line.arrowhead(.bar(width: 16))).height - 16) < 0.01)
            // The tip touches the label at either end, and the line stays between the arrowheads.
            let both = line.arrowhead(.triangle()).arrowhead(.circle(), at: .source)
            #expect(abs(bounds(both).minX - 40) < 0.01 && abs(bounds(both).maxX - 140) < 0.01)
            // Your own arrowhead has its tip at zero, and the line arrives from the left.
            var flag = Path()
            flag.addRect(CGRect(x: -10, y: -20, width: 10, height: 20))
            let own = bounds(line.arrowhead(GraphArrowhead(path: flag)))
            #expect(abs(own.minY - 10) < 0.01 && abs(own.maxY - 30) < 0.01 && abs(own.maxX - 140) < 0.01)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLineCanKeepADistance() throws {
            let places = ["A": CGPoint(x: 20, y: 30), "B": CGPoint(x: 160, y: 30)]
            let line = try #require(Drawing([("A", "B")], .fixed(places)).line("A", "B"))
            let bounds = line.gap(5).path(in: .zero).boundingRect
            #expect(abs(bounds.minX - 45) < 0.01 && abs(bounds.maxX - 135) < 0.01)
            // Nothing is left of a line that is shorter than its gaps.
            #expect(line.gap(80).path(in: .zero).isEmpty)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func dashesDoNotReachTheArrowhead() throws {
            let places = ["A": CGPoint(x: 20, y: 30), "B": CGPoint(x: 160, y: 30)]
            let line = try #require(Drawing([("A", "B")], .fixed(places)).line("A", "B"))
            // A single dash covers the first ten points only.
            let style = StrokeStyle(lineWidth: 2, dash: [10, 1_000])
            let picture = try Picture(
                of: line.arrowhead(.triangle(length: 12, width: 12)).drawn(with: Picture.Paint.red.color, style: style).frame(width: 180, height: 60)
            )
            #expect(picture.paint(x: 45, y: 30) == .red)
            #expect(picture.paint(x: 90, y: 30) == nil)
            #expect(picture.paint(x: 134, y: 30) == .red)
            // Both sides of an open arrowhead are solid, too.
            let open = try Picture(
                of: line.arrowhead(.open(length: 12, width: 12)).drawn(with: Picture.Paint.red.color, style: style).frame(width: 180, height: 60)
            )
            let sides = [open.paint(x: 130, y: 25), open.paint(x: 130, y: 35)]
            #expect(sides == [.red, .red])
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aRoutingCanBeYourOwn() throws {
            // Goes to the destination by way of a point below.
            struct Detour: GraphLineRouting {
                func path(for configuration: Configuration) -> SwiftUI.Path {
                    let (start, end) = (configuration.start, configuration.end)
                    return SwiftUI.Path { path in
                        path.move(to: start)
                        path.addLine(to: CGPoint(x: (start.x + end.x) / 2, y: start.y + 50))
                        path.addQuadCurve(to: end, control: CGPoint(x: end.x, y: start.y + 50))
                    }
                }
            }
            let places = ["A": CGPoint(x: 20, y: 30), "B": CGPoint(x: 160, y: 30)]
            let line = try #require(Drawing([("A", "B")], .fixed(places)).line).routing(Detour())
            // Points, angles, gaps and arrowheads follow the path.
            #expect(isClose(line.point(at: 0), CGPoint(x: 40, y: 30)) && isClose(line.point(at: 1), CGPoint(x: 140, y: 30)))
            #expect(isClose(line.point(at: hypot(50, 50) / line.length), CGPoint(x: 90, y: 80)))
            #expect(abs(line.angle(at: 0).degrees - 45) < 1 && abs(line.angle(at: 1).degrees + 90) < 1)
            let arrowhead = line.arrowhead(.triangle(length: 10, width: 20)).path(in: .zero).boundingRect
            #expect(abs(arrowhead.maxX - 150) < 0.5)
            #expect(isClose(line.gap(10).path(in: .zero).currentPoint, CGPoint(x: 140, y: 40), within: 11))
            // A line can always take the shape of its routing, also for a loop.
            #expect(try #require(Drawing([("A", "A")], .fixed(places)).line).routing(Detour()).length > 50)
        }

        // MARK: - Moving vertices

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test(arguments: [false, true])
        func linesFollowAVertexThatMoves(isFixed: Bool) throws {
            let places = ["A": CGPoint(x: 100, y: 50), "B": CGPoint(x: 60, y: 150), "C": CGPoint(x: 140, y: 150)]
            let edges = [("A", "B"), ("A", "C"), ("B", "B")]
            func draw(_ offset: CGSize, _ layout: some GraphLayout) throws -> Drawing {
                let style = TestDiagramStyle { configuration in
                    configuration.vertices.arranged(by: layout) { $0.offset($0.id == AnyHashable("B") ? offset : .zero) }
                        .graphBackground { _ in configuration.edges }
                }
                return try Drawing(edges, style)
            }
            func draw(_ offset: CGSize) throws -> Drawing { isFixed ? try draw(offset, .fixed(places)) : try draw(offset, .layered(spacing: 40)) }
            let before = try draw(.zero)
            let after = try draw(CGSize(width: 12, height: -9))
            #expect(after.frames["A"] == before.frames["A"] && after.frames["C"] == before.frames["C"])
            #expect(after.frames["B"] == before.frames["B"]?.offsetBy(dx: 12, dy: -9))
            #expect(after.line("A", "C")?.point(at: 1) == before.line("A", "C")?.point(at: 1))
            let frame = try #require(after.frames["B"])
            let end = try #require(after.line("A", "B")?.point(at: 1))
            #expect(frame.insetBy(dx: -0.01, dy: -0.01).contains(end) && !frame.insetBy(dx: 1, dy: 1).contains(end))
            #expect(abs((after.line("B", "B")?.point(at: 0).x ?? 0) - frame.maxX) < 0.01)
            // The rest of the diagram stays where it is.
            #expect(after.picture?.width == before.picture?.width && after.picture?.height == before.picture?.height)
        }
    }
#endif
