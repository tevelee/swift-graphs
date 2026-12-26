#if canImport(SwiftUI)
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct LayerSweepTests {
        @Test func aReverseSweepCanRegroupTheSources() {
            let edges = [(0, 4), (1, 5), (2, 4), (3, 5)]
            #expect(crossings(edges, count: 6, passes: 1) == 1)
            #expect(crossings(edges, count: 6, passes: 2) == 0)
        }

        @Test func morePassesNeverLoseABetterArrangement() {
            // Compare against a quadratic, geometric oracle for every small two-column network.
            for mask in 1 ..< 512 {
                let edges = (0 ..< 9).filter { (mask >> $0) & 1 != 0 }.map { ($0 / 3, 3 + $0 % 3) }
                let counts = [0, 1, 2, 4, 8].map { crossings(edges, count: 6, passes: $0) }
                #expect(counts == counts.sorted(by: >))
            }
        }

        @Test func explicitOrderTakesPrecedenceAndDisablingRestoresInputOrder() {
            let layout = GraphDiagramLayout<Int>.layered(axis: .vertical)
            let edges = [GraphDiagramConnection(source: 0, destination: 3), .init(source: 1, destination: 4), .init(source: 2, destination: 3)]
            let sizes = Array(repeating: CGSize(width: 20, height: 10), count: 5)
            func centers(_ layout: GraphDiagramLayout<Int>) -> [CGPoint] {
                layout.prepare(Array(0 ..< 5), edges, true).positions(sizes)
            }
            #expect(centers(layout.minimizeCrossings().ordered(by: <)) == centers(layout.ordered(by: <)))
            #expect(centers(layout.minimizeCrossings().minimizeCrossings(false)) == centers(layout))
            #expect(centers(layout.minimizeCrossings(passes: -1)) == centers(layout))
        }

        private func crossings(_ edges: [(Int, Int)], count: Int, passes: Int) -> Int {
            let layout = GraphDiagramLayout<Int>.layered().minimizeCrossings(passes: passes)
            let routes = edges.map { GraphDiagramConnection(source: $0.0, destination: $0.1) }
            let plan = layout.prepare(Array(0 ..< count), routes, true)
            let points = plan.positions(Array(repeating: CGSize(width: 16, height: 16), count: count))
            var result = 0
            for (a, b) in edges {
                for (c, d) in edges where points[a].y < points[c].y && points[b].y > points[d].y {
                    result += 1
                }
            }
            return result
        }
    }
#endif
