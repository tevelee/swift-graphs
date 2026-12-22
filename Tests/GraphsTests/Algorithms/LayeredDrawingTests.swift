import Graphs
import Testing

struct LayeredDrawingTests {
    private typealias Drawing = LayeredDrawing<Int, SimpleEdge<Int>>

    private func graph(_ edges: [(Int, Int)]) -> InlineGraph<Int, SimpleEdge<Int>> { InlineGraph(edges: edges) }

    @Test func aChainIsAStraightLine() {
        let drawing = InlineGraph(edges: [("A", "B"), ("B", "C")]).layeredDrawing()
        #expect(drawing.layers == [["A"], ["B"], ["C"]])
        #expect(["A", "B", "C"].map { drawing.positions[$0] } == [.init(x: 0, y: 0), .init(x: 0, y: 1), .init(x: 0, y: 2)])
        #expect(drawing.routes.map(\.points.count) == [2, 2])
        #expect(drawing.width == 0)
        #expect(drawing.height == 2)
    }

    @Test func parentsAreCenteredOverTheirChildren() throws {
        let drawing = InlineGraph(edges: [("App", "Feed"), ("App", "Profile"), ("Feed", "Core"), ("Profile", "Core")]).layeredDrawing(
            spacing: 40,
            layerSpacing: 100
        )
        #expect(drawing.layers == [["App"], ["Feed", "Profile"], ["Core"]])
        let x = drawing.positions.mapValues(\.x)
        #expect(try abs(#require(x["App"]) - 20) < 0.01)
        #expect(try abs(#require(x["Core"]) - 20) < 0.01)
        #expect(try abs(#require(x["Profile"]) - 40) < 0.01)
        #expect(drawing.positions["Core"]?.y == 200)
    }

    @Test func layersAreReorderedToAvoidCrossings() {
        let drawing = graph([(1, 6), (2, 5), (3, 4), (1, 5)]).layeredDrawing()
        #expect(crossings(in: drawing) == 0)
    }

    /// The edge from the first to the last vertex makes room for itself instead of running through the others.
    @Test func longEdgesGoAroundVertices() throws {
        let drawing = graph([(1, 2), (2, 3), (3, 4), (1, 4)]).layeredDrawing()
        let long = try #require(drawing.routes.first { $0.edge.source == 1 && $0.edge.destination == 4 })
        #expect(long.points.first == drawing.positions[1])
        #expect(long.points.last == drawing.positions[4])
        for vertex in [2, 3] {
            let position = try #require(drawing.positions[vertex])
            #expect(abs(x(of: long.points, at: position.y) - position.x) > 0.45)
        }
    }

    @Test func anEdgeThatClosesACyclePointsUp() throws {
        let drawing = graph([(1, 2), (2, 3), (3, 1)]).layeredDrawing()
        #expect(drawing.layers == [[1], [2], [3]])
        let back = try #require(drawing.routes.first { $0.isReversed })
        #expect(drawing.routes.filter(\.isReversed).count == 1)
        #expect(back.edge.source == 3)
        #expect(back.points.first == drawing.positions[3])
        #expect(back.points.last == drawing.positions[1])
    }

    @Test func loopsAndParallelEdgesHaveRoutes() {
        let drawing = graph([(1, 1), (1, 2), (1, 2), (2, 1)]).layeredDrawing()
        #expect(drawing.layers == [[1], [2]])
        #expect(drawing.routes.map(\.points.count) == [1, 2, 2, 2])
        #expect(drawing.routes.map(\.isReversed) == [false, false, false, true])
    }

    @Test func isolatedVerticesAndEmptyGraphsAreDrawn() {
        #expect(InlineGraph<Int, SimpleEdge<Int>>().layeredDrawing().layers.isEmpty)
        let drawing = InlineGraph<Int, SimpleEdge<Int>>(vertices: [1, 2, 3], edges: [(2, 3)]).layeredDrawing()
        #expect(drawing.layers == [[1, 2], [3]])
        #expect(drawing.positions.count == 3)
    }

    @Test func anUndirectedGraphListsEachEdgeOnce() {
        let roads = WeightedGraph<String, UInt>(edges: [("A", "B", 1), ("B", "C", 1), ("A", "C", 1)]).undirected()
        let drawing = roads.layeredDrawing()
        #expect(drawing.routes.count == 3)
        #expect(drawing.positions.count == 3)
    }

    @Test func aTreeHasNoCrossings() {
        for _ in 0 ..< 40 {
            let drawing = graph((1 ..< 60).map { (Int.random(in: 0 ..< $0), $0) }).layeredDrawing()
            #expect(crossings(in: drawing) == 0)
        }
    }

    /// Checks everything a drawing promises on random graphs with and without cycles.
    @Test func randomDrawingsKeepEveryPromise() throws {
        for round in 0 ..< 60 {
            let isAcyclic = round.isMultiple(of: 2)
            let count = 2 + round
            let edges = (0 ..< Int.random(in: 0 ... count * 2)).map { _ -> (Int, Int) in
                let pair = (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count))
                return isAcyclic && pair.0 > pair.1 ? (pair.1, pair.0) : pair
            }
            let widths = (0 ..< count).map { _ in Double.random(in: 0 ... 5) }
            let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: Array(0 ..< count), edges: edges)
            let drawing = graph.layeredDrawing(spacing: 2, layerSpacing: 3) { widths[$0] }
            #expect(drawing.layers.flatMap { $0 }.sorted() == Array(0 ..< count))
            #expect(drawing.routes.map(\.edge) == Array(graph.edges()))

            var left = Double.infinity
            var right = 0.0
            for (index, layer) in drawing.layers.enumerated() {
                #expect(!layer.isEmpty)
                let positions = try layer.map { try #require(drawing.positions[$0]) }
                #expect(positions.allSatisfy { $0.y == Double(index) * 3 })
                for (a, b) in zip(layer.indices, layer.indices.dropFirst()) {
                    let gap = (positions[b].x - widths[layer[b]] / 2) - (positions[a].x + widths[layer[a]] / 2)
                    #expect(gap > 1.999, "round \(round)")
                }
                for (vertex, position) in zip(layer, positions) {
                    left = min(left, position.x - widths[vertex] / 2)
                    right = max(right, position.x + widths[vertex] / 2)
                }
            }
            // An edge can be further to the left than any vertex.
            left = min(left, drawing.routes.flatMap(\.points).map(\.x).min() ?? left)
            #expect(abs(left) < 0.001)
            #expect(right <= drawing.width + 0.001)

            for route in drawing.routes {
                let (source, destination) = (route.edge.source, route.edge.destination)
                #expect(route.points.first == drawing.positions[source])
                #expect(route.points.last == drawing.positions[destination])
                let heights = route.points.map(\.y)
                #expect(zip(heights, heights.dropFirst()).allSatisfy { route.isReversed ? $0 > $1 : $0 < $1 })
                if isAcyclic { #expect(!route.isReversed) }
                #expect(route.points.allSatisfy { $0.x > -0.001 && $0.x < drawing.width + 0.001 })
                // Edges keep away from the vertices they pass.
                for (vertex, position) in drawing.positions where vertex != source && vertex != destination {
                    guard position.y > heights.min()!, position.y < heights.max()! else { continue }
                    #expect(abs(x(of: route.points, at: position.y) - position.x) > widths[vertex] / 2 + 0.999)
                }
            }
        }
    }

    /// The number of layers is the number of vertices on the longest path, so the drawing is as low as it can be.
    @Test func theDrawingIsAsLowAsPossible() {
        for _ in 0 ..< 40 {
            let edges = (0 ..< 40).map { _ -> (Int, Int) in
                let a = Int.random(in: 0 ..< 29)
                return (a, Int.random(in: a + 1 ..< 30))
            }
            var depth = [Int](repeating: 1, count: 30)
            for (a, b) in edges.sorted(by: { $0.0 < $1.0 }) { depth[b] = max(depth[b], depth[a] + 1) }
            #expect(graph(edges).layeredDrawing().layers.count == depth.max())
        }
    }

    /// Compares two-layer drawings with the best of all orders.
    @Test func crossingsAreCloseToTheMinimum() {
        var found = 0
        var best = 0
        for _ in 0 ..< 100 {
            let edges = (0 ..< 9).map { _ in (Int.random(in: 0 ..< 5), Int.random(in: 5 ..< 10)) }
            found += crossings(in: graph(edges).layeredDrawing())
            best += fewestCrossings(edges)
        }
        #expect(found >= best)
        #expect(Double(found) <= Double(best) * 1.5)
    }

    @Test func deepGraphsDoNotOverflowTheStack() {
        let drawing = graph((0 ..< 20_000).map { ($0, $0 + 1) }).layeredDrawing()
        #expect(drawing.layers.count == 20_001)
    }

    @Test func aCancelledTaskGetsNoDrawing() async {
        let modules = graph([(1, 2), (2, 3)])
        let isCancelled = await Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            return (try? modules.withTaskCancellation { $0.layeredDrawing().layers }) == nil
        }.value
        #expect(isCancelled)
    }

    // MARK: - Helpers

    /// Where a route is at a given height.
    private func x(of points: [DrawingPoint], at y: Double) -> Double {
        for (a, b) in zip(points, points.dropFirst()) where min(a.y, b.y) <= y && y <= max(a.y, b.y) {
            return a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y)
        }
        return .infinity
    }

    /// Counts pairs of different edges that change sides between two layers.
    private func crossings(in drawing: Drawing) -> Int {
        var pieces: [Double: Set<[Double]>] = [:]
        for route in drawing.routes {
            let points = route.points.sorted { $0.y < $1.y }
            guard let first = points.first, let last = points.last else { continue }
            for layer in stride(from: first.y, to: last.y, by: 1) {
                pieces[layer, default: []].insert([x(of: points, at: layer), x(of: points, at: layer + 1)])
            }
        }
        return pieces.values.reduce(0) { total, pieces in
            let pieces = Array(pieces)
            return total
                + pieces.indices.reduce(0) { sum, i in
                    sum + pieces[..<i].reduce(0) { ($1[0] - pieces[i][0]) * ($1[1] - pieces[i][1]) < -0.000_1 ? $0 + 1 : $0 }
                }
        }
    }

    private func fewestCrossings(_ edges: [(Int, Int)]) -> Int {
        func orders(_ items: [Int]) -> [[Int]] {
            guard !items.isEmpty else { return [[]] }
            return items.indices.flatMap { index in
                var rest = items
                let first = rest.remove(at: index)
                return orders(rest).map { [first] + $0 }
            }
        }
        let links = Set(edges.map { [$0.0, $0.1] }).map { ($0[0], $0[1]) }
        // For a fixed upper order, the best lower order follows from the crossings of each pair of vertices.
        return orders(Array(0 ..< 5)).map { upper in
            var place = [Int](repeating: 0, count: 5)
            for (index, vertex) in upper.enumerated() { place[vertex] = index }
            var pairs = [[Int]](repeating: Array(repeating: 0, count: 5), count: 5)
            for (a, b) in links { for (c, d) in links where place[a] > place[c] && b != d { pairs[b - 5][d - 5] += 1 } }
            // The cost of putting each set of vertices first.
            var cost = [Int](repeating: .max, count: 32)
            cost[0] = 0
            for set in 0 ..< 32 {
                for next in 0 ..< 5 where set & (1 << next) == 0 {
                    let added = (0 ..< 5).reduce(0) { set & (1 << $1) == 0 ? $0 : $0 + pairs[$1][next] }
                    cost[set | 1 << next] = min(cost[set | 1 << next], cost[set] + added)
                }
            }
            return cost[31]
        }.min()!
    }
}
