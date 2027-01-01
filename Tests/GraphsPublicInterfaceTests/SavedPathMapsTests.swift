import Graphs
import Testing

@Test func projectsSavedLabels() {
    let result = SingleSourceShortestPaths<Int, Int, Int>(
        source: 0,
        distances: [0: .finite(0), 1: .finite(2), 2: .infinite],
        predecessors: [1: 4],
        hasNegativeCycle: false
    )
    #expect(result.distanceMap[2] == .infinite && result.distanceMap[3] == nil)
    #expect(result.predecessorMap[1] == 4 && result.predecessorMap[0] == nil)
}

@Test func boundMapsPreserveSavedLabels() {
    let graph = InlineGraph(edges: [(0, 1), (2, 2)])
    let edge = SimpleEdge(source: 0, destination: 1)
    func values<Value>(_ map: some PropertyMap<Int, Value>) -> [Value] {
        (0 ... 3).map { map[$0] }
    }

    for status in [ShortestPathStatus.complete, .incomplete, .negativeCycle] {
        let saved = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .infinite],
            predecessors: [1: edge],
            hasNegativeCycle: status == .negativeCycle,
            isComplete: status != .incomplete
        )
        let bound = BoundPaths(graph: graph, paths: saved)
        #expect(values(bound.distanceMap) == values(saved.distanceMap))
        #expect(values(bound.predecessorMap) == values(saved.predecessorMap))
    }
}

private func sharedValue<Key: Sendable, Value: Sendable>(
    _ map: some PropertyMap<Key, Value> & Sendable,
    at key: Key
) async -> Value {
    await Task.detached { map[key] }.value
}

@Test func savedMapsShareOnlyTheRequestedLabels() async {
    final class Road {}
    final class Roads: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Road

        func outgoingEdges(of vertex: Int) -> [Road] { [] }
        func source(of edge: Road) -> Int? { nil }
        func destination(of edge: Road) -> Int? { nil }
    }

    let row = SingleSourceShortestPaths<Int, Road, Int>(distances: [0: .finite(0)], predecessors: [:], hasNegativeCycle: false)
    let bound = BoundPaths(graph: Roads(), paths: row)
    #expect(await sharedValue(row.distanceMap, at: 0) == .finite(0))
    #expect(await sharedValue(bound.distanceMap, at: 0) == .finite(0))
    #expect(bound.predecessorMap[0] == nil)
}

@Test func boundMapsUseTheReadingTasksCancellation() async throws {
    let graph = InlineGraph(edges: [(0, 1)])
    let row = graph.shortestPaths(from: 0)
    let edge = graph.edges()[0]
    let saved = row.predecessorMap
    let checked = try graph.withTaskCancellation { $0.shortestPaths(from: 0) }
    let costs = checked.distanceMap
    let arrivals = checked.predecessorMap

    await Task {
        withUnsafeCurrentTask { $0?.cancel() }
        #expect(costs[1] == nil)
        #expect(arrivals[1] == nil)
        #expect(saved[1] == edge)
    }.value
    #expect(await sharedValue(costs, at: 1) == .finite(1))
    #expect(await sharedValue(arrivals, at: 1) == edge)
    #expect(await sharedValue(saved, at: 1) == edge)
}

@Test func optionalPredecessorsDistinguishANilEdgeFromNoEdge() {
    let row = SingleSourceShortestPaths<Int, Int?, Int>(
        source: 0,
        distances: [0: .finite(0), 1: .finite(1)],
        predecessors: [0: nil, 1: .some(nil)],
        hasNegativeCycle: false
    )
    #expect(row.predecessorMap[0] == nil)
    #expect(row.predecessorMap[1] == .some(nil))
    #expect(row.predecessorMap[2] == nil)
}

@Test func tiedMapsKeepParallelArrivalsAndUnreachableCosts() async {
    var graph = KeyedGraph<Int, NoValue, String>()
    for stop in 0 ... 2 { graph.addVertex(stop) }
    let first = graph.addEdge(from: 0, to: 1, value: "Express")
    let second = graph.addEdge(from: 0, to: 1, value: "Local")
    let row = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
    let ordinary = graph.shortestPaths(from: 0)
    for vertex in 0 ... 3 {
        #expect(row.distanceMap[vertex] == ordinary.distanceMap[vertex])
    }
    #expect(await sharedValue(row.distanceMap, at: 1) == .finite(1))
    #expect(row.distanceMap[2] == .infinite)
    #expect(row.distanceMap[3] == nil)
    #expect(await sharedValue(row.predecessorMap, at: 1) == [first, second])
    #expect(row.predecessorMap[0] == nil)
    #expect(row.predecessorMap[2] == nil)
}

@Test func interruptedTieCollectionLeavesBothMapsEmpty() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
    let row = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(2).recordingAllPredecessors())
    #expect(!row.isComplete)
    for vertex in 0 ... 3 {
        #expect(row.distanceMap[vertex] == nil)
        #expect(row.predecessorMap[vertex] == nil)
    }
}
