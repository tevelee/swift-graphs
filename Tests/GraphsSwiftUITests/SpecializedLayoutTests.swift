#if canImport(SwiftUI)
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct SpecializedLayoutTests {
        private func placement(_ layout: GraphDiagramLayout<Int>, _ count: Int, _ edges: [(Int, Int)]) -> GraphDiagramPlacement {
            layout.prepare(Array(0 ..< count), edges.map { GraphDiagramConnection(source: $0.0, destination: $0.1) }, true)
        }

        private func checkSeparation(_ frames: [CGRect]) {
            for (index, frame) in frames.enumerated() {
                #expect(frame.midX.isFinite && frame.midY.isFinite)
                #expect(!frames.prefix(index).contains { $0.intersects(frame) })
            }
        }

        @Test func emptySingletonAndCyclicGraphs() {
            let layouts: [GraphDiagramLayout<Int>] = [
                .tree(root: 42), .radial(root: 42), .concentric(), .bipartite(), .forceDirected(),
                .swimlane { $0 % 2 }, .timeline { $0 % 2 },
            ]
            let sizes = (0 ..< 7).map { CGSize(width: 20 + 10 * $0, height: 42 - 3 * $0) }
            let edges = [(0, 1), (1, 2), (2, 0), (0, 1), (3, 3), (4, 5)]
            for layout in layouts {
                #expect(placement(layout, 0, []).positions([]).isEmpty)
                #expect(placement(layout, 1, []).positions([sizes[0]]).count == 1)
                let result = placement(layout, sizes.count, edges)
                #expect(result.routes.map(\.source) == edges.map(\.0))
                #expect(result.routes.map(\.destination) == edges.map(\.1))
                checkSeparation(result.frames(sizes: sizes))
            }
        }

        @Test func treeCentersParentsAcrossUnequalSubtreesAndPacksOtherComponents() {
            let sizes = [40, 100, 25, 30, 200, 15, 60, 25].map { CGSize(width: $0, height: 22) }
            let edges = [(2, 0), (0, 1), (1, 3), (1, 4), (5, 2), (6, 7)]
            let layout = GraphDiagramLayout<Int>.tree(root: 0).ordered(by: >).spacing(horizontal: 18, vertical: 31)
            let frames = placement(layout, sizes.count, edges).frames(sizes: sizes)
            checkSeparation(frames)
            #expect(frames[0].midX == (frames[1].midX + frames[2].midX) / 2)
            #expect(frames[1].midX == (frames[3].midX + frames[4].midX) / 2)
            #expect(frames[2].midX == frames[5].midX)
            #expect(frames[4].maxX + 18 == frames[3].minX)
            #expect(frames[0].maxY + 31 == frames[1].minY)
            #expect(frames[7].midY == frames[0].midY && frames[7].minX > frames[3].maxX)
            #expect(frames[6].midX == frames[7].midX)
        }

        @Test func radialUsesUndirectedHopCountsAndConcentricCountsBothLoopEnds() {
            let edges = [(0, 1), (2, 0), (1, 3), (3, 3)]
            let sizes = Array(repeating: CGSize(width: 30, height: 40), count: 5)
            let layout = GraphDiagramLayout<Int>.radial(root: 0).startAngle(.zero).clockwise(false).spacing(10)
            let points = placement(layout, 5, edges).positions(sizes)
            #expect(points[0] == .zero && points[1] == CGPoint(x: 60, y: 0))
            #expect(abs(points[2].x + 60) < 0.001)
            #expect(points[3].x == 120 && points[4].x == 180)
            let byDegree = placement(.concentric(), 5, edges).positions(sizes)
            #expect(byDegree[3] == .zero)
            #expect(byDegree[0].y < 0 && byDegree[1].y > 0)
            #expect(byDegree[4].y < byDegree[2].y && byDegree[2].y < byDegree[0].y)
        }

        @Test func bipartiteUsesOppositeSidesEvenWhenEdgesPointBackwards() {
            let edges = [(0, 1), (1, 2), (2, 3), (0, 3), (5, 4)]
            let sizes = Array(repeating: CGSize(width: 20, height: 16), count: 6)
            let frames = placement(.bipartite(axis: .vertical).spacing(40), 6, edges).frames(sizes: sizes)
            for (a, b) in edges {
                #expect(abs(frames[a].midY - frames[b].midY) == 56)
            }
            #expect(frames[0].midY == frames[4].midY)
        }

        @Test func timelinePreservesTimeGroupsAndSortsOnlyTies() {
            let times = [10, 4, 10, 20]
            let sizes = Array(repeating: CGSize(width: 40, height: 18), count: times.count)
            let layout = GraphDiagramLayout<Int>.timeline { times[$0] }.ordered(by: >).spacing(22)
            let result = placement(layout, times.count, [(1, 3)])
            let frames = result.frames(sizes: sizes)
            #expect(frames[1].maxX + 22 == frames[0].minX)
            #expect(frames[0].midX == frames[2].midX && frames[2].maxY < frames[0].minY)
            #expect(frames[2].maxX + 22 == frames[3].minX)
            #expect(result.routes.first?.bypass == .horizontal)
        }

        @Test func swimlanesReserveRoomForConcurrentTasksInOneLane() {
            let sizes = Array(repeating: CGSize(width: 40, height: 18), count: 5)
            let layout = GraphDiagramLayout<Int>.swimlane { $0 % 2 }.spacing(horizontal: 10, vertical: 30)
            let frames = placement(layout, 5, [(0, 2), (0, 4), (1, 4), (2, 3), (4, 3)]).frames(sizes: sizes)
            #expect(frames[0].midY == frames[4].midY && frames[1].midY == frames[3].midY)
            #expect(frames[0].maxY + 30 == frames[1].minY)
            #expect(frames[0].maxX + 10 == frames[2].minX)
            #expect(frames[2].maxX + 10 == frames[4].minX)
            #expect(frames[4].maxX + 10 == frames[3].minX)
        }

        @Test func forceLayoutIsRepeatableAndClampsTheWorkBudget() {
            let sizes = (0 ..< 16).map { CGSize(width: 18 + 3 * $0, height: 30) }
            let edges = (1 ..< 12).map { (0, $0) } + [(2, 3), (4, 5), (1, 2), (12, 12)]
            func frames(_ iterations: Int) -> [CGRect] {
                placement(.forceDirected(iterations: iterations), sizes.count, edges).frames(sizes: sizes)
            }
            let result = frames(60)
            checkSeparation(result)
            #expect(result == frames(60))
            #expect(result != frames(0))
            #expect(frames(-1) == frames(0))
            #expect(frames(Int.max) == frames(200))
            let withoutEdges = placement(.forceDirected(), sizes.count, []).frames(sizes: sizes)
            #expect(result != withoutEdges)
        }
    }
#endif
