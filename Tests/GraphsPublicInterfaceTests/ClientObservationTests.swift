import Graphs
import Testing

private protocol EdgeCountStrategy: AlgorithmObserving {
    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> Int
}

private struct EdgeCounter: EdgeCountStrategy {
    typealias Event = Int

    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Int>?) -> Int {
        let total = graph.edgeCount
        observation?.receive(total)
        return total
    }
}

extension ObservedAlgorithm: EdgeCountStrategy where Base: EdgeCountStrategy {
    fileprivate func count(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> Int {
        withObservation(observation) { base, combined in
            base.count(in: graph, observation: combined)
        }
    }
}

struct ClientObservationTests {
    @Test func aClientOperationForwardsItsResultAndEveryObservation() {
        var roads = AdjacencyList()
        let stop = roads.addVertex()
        roads.addEdge(from: stop, to: stop)
        var calls: [String] = []
        let positive = AlgorithmEventCase<Int, Int> { $0 > 0 ? $0 : nil }
        let counter = EdgeCounter()
            .observing { calls.append("first \($0)") }
            .observing(positive) { calls.append("second \($0)") }

        let total = counter.count(in: roads, observation: .init { calls.append("invocation \($0)") })
        #expect(total == 1)
        #expect(calls == ["first 1", "second 1", "invocation 1"])
        calls.removeAll()
        #expect(counter.count(in: AdjacencyList(), observation: nil) == 0)
        #expect(calls == ["first 0"])
    }

    @Test func throwingClientOperationPropagatesItsError() {
        enum CountError: Error { case unavailable }
        let counter = EdgeCounter().observing { _ in }
        #expect(throws: CountError.unavailable) {
            try counter.withObservation(nil) { _, _ in throw CountError.unavailable }
        }
    }

    @Test func configuringAnObservedSearchPreservesLazyEventsAndTheOriginalPolicy() {
        var roads = AdjacencyList()
        let start = roads.addVertex()
        let end = roads.addVertex()
        roads.addEdge(from: start, to: end)
        var discoveries: [AdjacencyList.VertexDescriptor] = []
        let search = BreadthFirstSearch<AdjacencyList>().observing(.vertexDiscovered) { discoveries.append($0) }
        let blocked = search.configuring { $0.allowingTraversal { _, to in to != end } }
        let visits = roads.search(from: start, using: blocked)

        #expect(discoveries.isEmpty)
        #expect(visits.map(\.currentVertex) == [start])
        #expect(discoveries == [start])
        #expect(roads.search(from: start, using: search).map(\.currentVertex) == [start, end])
        #expect(discoveries == [start, start, end])
    }
}
