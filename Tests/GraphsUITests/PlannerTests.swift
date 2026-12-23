#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsUI
    import SwiftUI
    import Testing

    /// Random numbers that are the same in every run (SplitMix64).
    private struct RandomBits: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var bits = state
            bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
            bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
            return bits ^ (bits >> 31)
        }
    }

    private struct Diamond: Shape {
        func path(in rect: CGRect) -> SwiftUI.Path {
            SwiftUI.Path { path in
                path.addLines([
                    CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.midY), CGPoint(x: rect.midX, y: rect.maxY),
                    CGPoint(x: rect.minX, y: rect.midY),
                ])
                path.closeSubpath()
            }
        }
    }

    @MainActor
    struct PlannerTests {
        /// Counts how often it arranges vertices.
        private final class Counter: @unchecked Sendable { var count = 0 }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        private struct CountingLayout: GraphLayout, Equatable {
            let counter: Counter
            var distance: CGFloat = 50

            func arrange(_ placement: inout GraphPlacement) {
                counter.count += 1
                for (index, vertex) in placement.vertices.enumerated() { placement.place(vertex, at: CGPoint(x: distance * CGFloat(index), y: 0)) }
            }

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.distance == rhs.distance }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        private func request(_ layout: some GraphLayout, _ sizes: [CGSize], _ edges: [GraphDiagramStyleConfiguration.Edge] = []) -> GraphPlanRequest {
            let links = edges.map { edge in
                GraphPlanRequest.Link(id: edge.id, source: edge.source.base as? Int ?? 0, destination: edge.destination.base as? Int ?? 0, lane: edge.lane)
            }
            var request = GraphPlanRequest(layout: layout, vertices: sizes.indices.map { AnyHashable($0) }, links: links, layoutDirection: .leftToRight)
            request.sizes = sizes
            return request
        }

        /// The shapes of vertices, each with a formula for its border.
        private enum Outline: CaseIterable {
            case none, ellipse, capsule, rounded, diamond

            @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
            var shape: AnyShape? {
                switch self {
                    case .none: nil
                    case .ellipse: AnyShape(Ellipse())
                    case .capsule: AnyShape(Capsule(style: .circular))
                    case .rounded: AnyShape(RoundedRectangle(cornerRadius: 4, style: .circular))
                    case .diamond: AnyShape(Diamond())
                }
            }

            func hasOnBorder(_ point: CGPoint, in frame: CGRect) -> Bool {
                let (x, y, a, b) = (abs(point.x - frame.midX), abs(point.y - frame.midY), frame.width / 2, frame.height / 2)
                func isOnRoundedBorder(_ radius: CGFloat) -> Bool {
                    let (dx, dy) = (x - a + radius, y - b + radius)
                    return abs(hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - radius) < 0.02
                }
                switch self {
                    case .none: return isOnRoundedBorder(0)
                    case .ellipse: return abs(hypot(x / a, y / b) - 1) < 0.01
                    case .capsule: return isOnRoundedBorder(min(a, b))
                    case .rounded: return isOnRoundedBorder(4)
                    case .diamond: return abs(x / a + y / b - 1) < 0.01
                }
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test(arguments: 0 ..< 60)
        func linesConnectTheBordersOfTheirVertices(seed: Int) {
            var random = RandomBits(state: UInt64(seed) + 1)
            func pick<T>(_ values: [T]) -> T { values[Int(random.next() % UInt64(values.count))] }
            for _ in 0 ..< 10 {
                let count = pick([1, 2, 3, 5, 9, 14])
                let numbers = Array(0 ..< count)
                let pairs = (0 ..< pick([0, 1, 4, 12, 25])).map { _ in (source: pick(numbers), destination: pick(numbers)) }
                let edges = GraphDiagram(InlineGraph(vertices: numbers, edges: pairs)) { _ in EmptyView() }.edges()
                let sizes = numbers.map { _ in CGSize(width: pick([10, 40, 90]), height: pick([10, 24, 60])) }
                let points = numbers.map { ($0, CGPoint(x: CGFloat($0 % 4) * 150 + 60, y: CGFloat($0 / 4) * 130 + 50)) }
                let layered = LayeredGraphLayout(
                    toward: pick([.bottom, .top, .leading, .trailing]),
                    spacing: pick([0, 4, 24]),
                    layerSpacing: pick([0, 20, 48]),
                    alignment: pick([.start, .center, .end]),
                    spreadsLines: pick([true, false])
                )
                let layouts: [any GraphLayout] = [
                    layered, layered, CircularGraphLayout(spacing: 12), FixedGraphLayout(Dictionary(uniqueKeysWithValues: points)),
                ]
                let layout = pick(layouts)
                let plan = GraphPlan(request(layout, sizes, edges))
                let area = CGRect(origin: .zero, size: plan.size).insetBy(dx: -0.01, dy: -0.01)

                // Someone can have moved the vertices, too.
                let isMoved = pick([false, true])
                let outlines = numbers.map { _ in pick(Outline.allCases) }
                var frames: [CGRect] = []
                var vertices: [AnyHashable: (frame: CGRect, outline: (frame: CGRect, path: (CGRect) -> SwiftUI.Path)?)] = [:]
                for number in numbers {
                    var frame = plan.frames[number] ?? .null
                    let isInside = area.contains(frame)
                    #expect(isInside)
                    if isMoved { frame = frame.offsetBy(dx: pick([-20, 0, 7]), dy: pick([-9, 0, 30])) }
                    frames.append(frame)
                    vertices[number] = (frame, outlines[number].shape.map { shape in (frame, { shape.path(in: $0) }) })
                }
                let scene = GraphScene(vertices: vertices, plans: [(plan, CGRect(origin: .zero, size: plan.size))])
                for edge in edges {
                    guard let line = scene.line(of: edge), let source = edge.source.base as? Int, let destination = edge.destination.base as? Int else {
                        Issue.record("\(edge.id) has no line")
                        continue
                    }
                    guard line.length > 0 else {
                        // Vertices that touch have no line between them.
                        let isClose = frames[source].insetBy(dx: -1, dy: -1).intersects(frames[destination])
                        #expect(isClose)
                        continue
                    }
                    let isConnected =
                        outlines[source].hasOnBorder(line.point(at: 0), in: frames[source])
                        && outlines[destination].hasOnBorder(line.point(at: 1), in: frames[destination])
                    #expect(
                        isConnected,
                        """
                        \(line.point(at: 0)) on \(outlines[source]) \(frames[source]) to \(line.point(at: 1)) on \(outlines[destination]) \
                        \(frames[destination]) in \(layout)
                        """
                    )
                    if edge.isLoop, !isMoved {
                        let isVisible = area.contains(line.path(in: .zero).boundingRect.insetBy(dx: 0, dy: 3))
                        #expect(isVisible, "\(line.path(in: .zero).boundingRect) in \(area)")
                    }
                }
            }
        }

        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func verticesThatTouchHaveNoLineBetweenThem() throws {
            let edges = GraphDiagram(InlineGraph(edges: [(0, 1)])) { _ in EmptyView() }.edges()
            func line(distance: CGFloat) throws -> GraphLine {
                let frames = [CGRect(x: 0, y: 0, width: 40, height: 20), CGRect(x: distance, y: 0, width: 40, height: 20)]
                return try #require(GraphScene(vertices: [0: (frames[0], nil), 1: (frames[1], nil)], plans: []).line(of: edges[0]))
            }
            #expect(try line(distance: 60).point(at: 0) == CGPoint(x: 40, y: 10))
            #expect(try line(distance: 60).point(at: 1) == CGPoint(x: 60, y: 10))
            for distance: CGFloat in [40, 25, 0] {
                let line = try line(distance: distance)
                #expect(line.path(in: .zero).isEmpty)
                // A label on the line stays between the vertices.
                #expect(line.midpoint == CGPoint(x: 20 + distance / 2, y: 10))
            }
        }

        /// Large graphs take a while, and SwiftUI asks for the same positions several times.
        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func onlyAChangeArrangesTheVerticesAgain() {
            let (counter, planner) = (Counter(), GraphPlanner())
            let sizes = [CGSize(width: 10, height: 10), CGSize(width: 20, height: 10)]
            for _ in 0 ..< 3 { #expect(planner.plan(for: request(CountingLayout(counter: counter), sizes)).centers[1].x == 50) }
            #expect(counter.count == 1)
            #expect(planner.plan(for: request(CountingLayout(counter: counter, distance: 80), sizes)).centers[1].x == 80)
            #expect(planner.plan(for: request(CountingLayout(counter: counter), sizes.reversed())).size.width == 55)
            #expect(planner.plan(for: request(CountingLayout(counter: counter), [sizes[0]])).centers.count == 1)
            #expect(counter.count == 4)
        }

        /// A layout that cannot be compared could have changed with every update of the view.
        @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
        @Test func aLayoutWithoutEqualityRunsOncePerUpdate() {
            let (counter, planner) = (Counter(), GraphPlanner())
            let layout = TestLayout { _ in counter.count += 1 }
            let first = request(layout, [CGSize(width: 10, height: 10)])
            for _ in 0 ..< 3 { _ = planner.plan(for: first) }
            #expect(counter.count == 1)
            _ = planner.plan(for: request(layout, first.sizes))
            #expect(counter.count == 2)
        }
    }
#endif
