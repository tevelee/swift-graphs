import Graphs
import Testing

struct ProductCancellationTests {
    private typealias Vertex = Pair<Int, Int>
    private static let start = Vertex(0, 0)
    private static let end = Vertex(1, 1)

    private static func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
        _ product: G,
        steps: Int,
        optedIn: Bool
    ) where G.VertexDescriptor == Vertex {
        let view = product.filtered().memoized()
        let paths = view.search(from: start, using: .bfs()).settledPaths()
        let distance = paths.distance(to: end)
        #expect(distance == (optedIn ? nil : steps))
        #expect(paths.hasReached(start) == !optedIn)
        #expect(view.outgoingEdges(of: start).isEmpty == optedIn)
        #expect(view.incomingEdges(of: end).isEmpty == optedIn)
        #expect(view.reversed().search(from: end, using: .bfs()).settledPaths().distance(to: start) == distance)
        let nested = view.cartesianProduct(with: InlineGraph(edges: [(0, 1)]))
        let outer = nested.search(from: .init(start, 0), using: .bfs()).settledPaths()
        #expect(outer.distance(to: .init(start, 1)) == (optedIn ? nil : 1))
    }

    private static func checkProducts<L: BidirectionalGraph & VertexListGraph & EdgeListGraph, R: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
        _ left: L,
        _ right: R,
        optedIn: Bool
    ) where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
        check(left.cartesianProduct(with: right), steps: 2, optedIn: optedIn)
        check(left.strongProduct(with: right), steps: 1, optedIn: optedIn)
        check(left.tensorProduct(with: right), steps: 1, optedIn: optedIn)
        check(left.lexicographicProduct(with: right), steps: 1, optedIn: optedIn)
    }

    @Test func eitherFactorOptsTheProductIntoCancellation() async {
        await Task {
            let factor = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges()
            let completed = try? factor.withTaskCancellation { view in
                withUnsafeCurrentTask { $0?.cancel() }
                Self.checkProducts(view, factor, optedIn: true)
                Self.checkProducts(factor, view, optedIn: true)
                Self.checkProducts(view, view, optedIn: true)
                Self.checkProducts(factor, factor, optedIn: false)
                return true
            }
            #expect(completed == nil)
        }.value
    }

    @Test func rootCollectionStopsWhenAProductFactorCancels() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            var reads = 0
            let count = try? graph.withTaskCancellation { view in
                let roots = (0 ..< 20).lazy.map { _ in
                    reads += 1
                    if reads == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return Self.start
                }
                let visits = graph.cartesianProduct(with: view).search(fromAnyOf: roots, using: .bfs())
                return Array(visits).count
            }
            #expect(count == nil)
            #expect(reads == 2)
        }.value
    }
}
