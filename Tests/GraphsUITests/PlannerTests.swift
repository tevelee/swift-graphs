#if canImport(SwiftUI)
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

    struct PlannerTests {
        /// Counts how often a planner arranges labels.
        private final class Counter: @unchecked Sendable { var count = 0 }

        private let input = DiagramInput(
            placement: .layered(LayerOptions(spacing: 24, layerSpacing: 48, alignment: 0, spreadsLines: false), .right),
            links: [.init(source: 0, destination: 1), .init(source: 0, destination: 2), .init(source: 2, destination: 2)],
            sizes: Array(repeating: CGSize(width: 40, height: 20), count: 3),
            outlines: Array(repeating: .rectangle, count: 3)
        )

        /// Whether a point is on the border of a label.
        private func isOnBorder(_ point: CGPoint, of vertex: Int, _ plan: DiagramPlan, _ input: DiagramInput) -> Bool {
            let (x, y) = (abs(point.x - plan.centers[vertex].x), abs(point.y - plan.centers[vertex].y))
            let (a, b) = (input.sizes[vertex].width / 2, input.sizes[vertex].height / 2)
            switch input.outlines[vertex] {
                case .rectangle: return x <= a + 0.01 && y <= b + 0.01 && (x >= a - 0.01 || y >= b - 0.01)
                case .ellipse: return abs(hypot(x / a, y / b) - 1) < 0.01
            }
        }

        @Test(arguments: 0 ..< 60)
        func linesConnectTheBordersOfTheirLabels(seed: Int) {
            var random = RandomBits(state: UInt64(seed) + 1)
            func pick<T>(_ values: [T]) -> T { values[Int(random.next() % UInt64(values.count))] }
            for _ in 0 ..< 10 {
                let count = pick([1, 2, 3, 5, 9, 14])
                let numbers = Array(0 ..< count)
                let options = LayerOptions(
                    spacing: pick([0, 4, 24]),
                    layerSpacing: pick([0, 20, 48]),
                    alignment: pick([-0.5, 0, 0.5]),
                    spreadsLines: pick([true, false])
                )
                let points = numbers.map { CGPoint(x: CGFloat($0 % 4) * 150 + 60, y: CGFloat($0 / 4) * 130 + 50) }
                let input = DiagramInput(
                    placement: pick([.layered(options, pick([.down, .up, .left, .right])), .circular(spacing: 12), .fixed(points)]),
                    links: (0 ..< pick([0, 1, 4, 12, 25])).map { _ in .init(source: pick(numbers), destination: pick(numbers)) },
                    sizes: numbers.map { _ in CGSize(width: pick([10, 40, 90]), height: pick([10, 24, 60])) },
                    outlines: numbers.map { _ in pick([.rectangle, .ellipse]) }
                )
                let plan = DiagramPlan(input)
                let area = CGRect(origin: .zero, size: plan.size).insetBy(dx: -0.01, dy: -0.01)
                for (center, size) in zip(plan.centers, input.sizes) {
                    let isInside = area.contains(CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height))
                    #expect(isInside)
                }
                for (link, line) in zip(input.links, plan.lines) where !link.isLoop {
                    let isConnected =
                        line.points.first.map { isOnBorder($0, of: link.source, plan, input) } == true
                        && line.points.last.map { isOnBorder($0, of: link.destination, plan, input) } == true
                    #expect(isConnected, "\(link) \(line.points) \(input)")
                }
                for (link, line) in zip(input.links, plan.lines) where link.isLoop {
                    let isVisible = line.points.count == 4 && line.points.allSatisfy(area.contains)
                    #expect(isVisible, "\(link) \(line.points) \(input)")
                }
            }
        }

        @Test func labelsThatTouchHaveNoLineBetweenThem() {
            func points(distance: CGFloat) -> [CGPoint] {
                DiagramPlan(
                    DiagramInput(
                        placement: .fixed([CGPoint(x: 20, y: 10), CGPoint(x: 20 + distance, y: 10)]),
                        links: [.init(source: 0, destination: 1)],
                        sizes: Array(repeating: CGSize(width: 40, height: 20), count: 2),
                        outlines: [.rectangle, .rectangle]
                    )
                ).lines[0].points
            }
            #expect(points(distance: 60) == [CGPoint(x: 40, y: 10), CGPoint(x: 60, y: 10)])
            #expect(points(distance: 40).isEmpty && points(distance: 25).isEmpty && points(distance: 0).isEmpty)
        }

        /// People drag labels in large diagrams, and the layers take a while.
        @Test func draggingALabelDoesNotArrangeTheLayersAgain() {
            let counter = Counter()
            let planner = DiagramPlanner { input in
                counter.count += 1
                return DiagramPlan(input)
            }
            let regular = planner.plan(for: input)
            for distance in 1 ... 5 {
                var moved = input
                moved.offsets = [.zero, .zero, CGSize(width: distance, height: 0)]
                let plan = planner.plan(for: moved)
                let expected = CGPoint(x: regular.centers[2].x + CGFloat(distance), y: regular.centers[2].y)
                #expect(plan.centers[2] == expected)
                #expect(plan.centers[1] == regular.centers[1])
                #expect(plan.lines[2].points.first?.x == (regular.lines[2].points.first?.x ?? 0) + CGFloat(distance))
            }
            let released = planner.plan(for: input)
            #expect(released.centers == regular.centers)
            #expect(counter.count == 1)
        }

        @Test func aChangeArrangesTheLayersAgain() {
            let counter = Counter()
            let planner = DiagramPlanner { input in
                counter.count += 1
                return DiagramPlan(input)
            }
            var changed = input
            changed.sizes[1].width = 90
            changed.offsets = [.zero, .zero, CGSize(width: 5, height: 0)]
            let plans = [planner.plan(for: input), planner.plan(for: changed)]
            #expect(plans[0].size.width + 50 == plans[1].size.width)
            #expect(counter.count == 2)
        }
    }
#endif
