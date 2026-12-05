import Graphs
import Testing

private actor RouteSearch {
    typealias Routes = LazyIncidenceGraph<Int, SimpleEdge<Int>, LazyMapCollection<[Int], SimpleEdge<Int>>>

    let destinations = [0: [1], 1: [2]]
    var breadthFirstEvents: [BreadthFirstSearch<Routes>.Event] = []
    var depthFirstEvents: [DepthFirstSearch<Routes>.Event] = []

    func run() {
        let routes = Routes(neighbors: { self.destinations[$0, default: []] })
        _ = routes.traverse(from: 0, using: .bfs().observing { self.breadthFirstEvents.append($0) })
        _ = routes.traverse(from: 0, using: .dfs().observing { self.depthFirstEvents.append($0) })
    }
}

struct TraversalEventTests {
    @Test func actorCanShareEventsFromLocalProvidersAndObservers() async {
        let search = RouteSearch()
        await search.run()
        let breadthFirst = await search.breadthFirstEvents
        let depthFirst = await search.depthFirstEvents
        #expect(breadthFirst.compactMap { if case .vertexExamined(let v) = $0 { v } else { nil } } == [0, 1, 2])
        #expect(depthFirst.compactMap { if case .vertexFinished(let v) = $0 { v } else { nil } } == [2, 1, 0])
    }
}
