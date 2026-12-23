#if canImport(SwiftUI)
    import Graphs
    import GraphsUI
    import SwiftUI
    import Testing

    @MainActor
    struct ArrangementAndLineTests {
        private func isClose(_ a: CGPoint?, _ b: CGPoint, within distance: CGFloat = 0.5) -> Bool {
            a.map { hypot($0.x - b.x, $0.y - b.y) <= distance } ?? false
        }

        // MARK: - Arrangements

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
            func height(_ alignment: GraphArrangement<String>.LayerAlignment) throws -> CGFloat? {
                let found = try Drawing([("A", "B"), ("A", "C")], .layered(layerSpacing: 30, alignment: alignment), sizes: sizes)
                // Each layer is only as high as its highest label.
                #expect(found.picture?.height == 20 + 30 + 60)
                return found.frames["C"]?.minY
            }
            #expect(try height(.start) == 50)
            #expect(try height(.center) == 70)
            #expect(try height(.end) == 90)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func linesCanSpreadAlongALabel() throws {
            let edges = [("A", "B"), ("A", "C"), ("A", "D"), ("B", "E"), ("C", "E"), ("D", "E")]
            func ends(_ attachment: GraphArrangement<String>.LineAttachment) throws -> (starts: Set<CGFloat>, ends: [CGFloat]) {
                let found = try Drawing(
                    edges,
                    .layered(attachment: attachment),
                    sizes: ["A": CGSize(width: 80, height: 20), "E": CGSize(width: 80, height: 20)]
                )
                let order = ["B", "C", "D"].sorted { (found.frames[$0]?.minX ?? 0) < (found.frames[$1]?.minX ?? 0) }
                let starts = Set(["B", "C", "D"].compactMap { found.line("A", $0)?.point(at: 0).x })
                return (starts, order.compactMap { found.line($0, "E")?.point(at: 1).x })
            }
            #expect(try ends(.center).starts.count == 1)
            let spread = try ends(.spread)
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
        @Test func anArrangementCanBeYourOwn() throws {
            let stairs = GraphArrangement<String>.custom { placement in
                var corner = CGPoint.zero
                for vertex in placement.vertices {
                    let size = placement.size(of: vertex)
                    placement.place(vertex, at: CGPoint(x: corner.x + size.width / 2, y: corner.y + size.height / 2))
                    corner = CGPoint(x: corner.x + size.width + 20, y: corner.y + size.height + 20)
                }
                for edge in placement.edges where edge.source == "A" && edge.destination == "C" {
                    placement.route(edge, through: [CGPoint(x: 20, y: 90)])
                }
            }
            let found = try Drawing([("A", "B"), ("B", "C"), ("A", "C")], stairs, sizes: ["B": CGSize(width: 60, height: 20)])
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
        @Test func longLinesDoNotWiggle() throws {
            let edges = [
                ("App", "Profile"), ("App", "Feed"), ("App", "Settings"), ("Profile", "Images"), ("Profile", "Network"), ("Feed", "Player"),
                ("Feed", "Network"), ("Player", "Images"), ("Images", "Storage"), ("Settings", "Storage"), ("Network", "Core"), ("Storage", "Core"),
                ("App", "Core"),
            ]
            let sizes = Dictionary(uniqueKeysWithValues: Set(edges.flatMap { [$0, $1] }).map { ($0, CGSize(width: 9 * $0.count + 20, height: 20)) })
            for (source, destination) in edges {
                let drawn = try #require(Drawing(edges, sizes: sizes).line(source, destination))
                let line = drawn.routing(.stepped(cornerRadius: 0)).arrowhead(nil)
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
            for routing in [GraphLineRouting.curved, .straight, .stepped(cornerRadius: 6), .stepped(), .arc(bend: 0.3)] {
                let line = line.routing(routing)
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
            let line = try #require(Drawing([("A", "B")], .fixed { places[$0] ?? .zero }).line("A", "B"))
            #expect(line.length == 100)
            #expect(isClose(line.point(at: 0.25), CGPoint(x: 65, y: 10), within: 0.01))
            #expect(isClose(line.midpoint, CGPoint(x: 90, y: 10), within: 0.01))
            #expect(isClose(line.point(at: 7), CGPoint(x: 140, y: 10), within: 0.01))
            #expect(abs(line.angle(at: 0.5).degrees) < 0.01)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func arrowheadsCanBeAnything() throws {
            let places = ["A": CGPoint(x: 20, y: 30), "B": CGPoint(x: 160, y: 30)]
            let line = try #require(Drawing([("A", "B")], .fixed { places[$0] ?? .zero }).line("A", "B"))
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
            let line = try #require(Drawing([("A", "B")], .fixed { places[$0] ?? .zero }).line("A", "B"))
            let bounds = line.gap(5).path(in: .zero).boundingRect
            #expect(abs(bounds.minX - 45) < 0.01 && abs(bounds.maxX - 135) < 0.01)
            // Nothing is left of a line that is shorter than its gaps.
            #expect(line.gap(80).path(in: .zero).isEmpty)
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func dashesDoNotReachTheArrowhead() throws {
            let places = ["A": CGPoint(x: 20, y: 30), "B": CGPoint(x: 160, y: 30)]
            let line = try #require(Drawing([("A", "B")], .fixed { places[$0] ?? .zero }).line("A", "B"))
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

        // MARK: - Moving labels

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test(arguments: [false, true])
        func linesFollowALabelThatMoves(isFixed: Bool) throws {
            let places = ["A": CGPoint(x: 100, y: 50), "B": CGPoint(x: 60, y: 150), "C": CGPoint(x: 140, y: 150)]
            let arrangement: GraphArrangement<String> = isFixed ? .fixed { places[$0] ?? .zero } : .layered(spacing: 40)
            let edges = [("A", "B"), ("A", "C"), ("B", "B")]
            let before = try Drawing(edges, arrangement)
            let after = try Drawing(edges, arrangement) { $0.vertexOffset { $0 == "B" ? CGSize(width: 12, height: -9) : .zero } }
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
