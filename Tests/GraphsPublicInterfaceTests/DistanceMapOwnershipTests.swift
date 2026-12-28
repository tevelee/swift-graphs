import Graphs
import Testing

struct DistanceMapOwnershipTests {
    private final class Counter {
        var copies = 0
    }

    private struct Distances: MutablePropertyMap {
        private final class Buffer {
            var values: [Int: Int] = [:]
        }

        private var buffer = Buffer()
        let counter: Counter

        init(_ counter: Counter) {
            self.counter = counter
        }

        subscript(vertex: Int) -> Int? {
            get { buffer.values[vertex] }
            set {
                if !isKnownUniquelyReferenced(&buffer) {
                    let copy = Buffer()
                    copy.values = buffer.values
                    buffer = copy
                    counter.copies += 1
                }
                buffer.values[vertex] = newValue
            }
        }
    }

    @Test func zeroHopsAreRecordedInSharedStorage() {
        final class SharedDistances: MutablePropertyMap {
            var values: [Int: Int] = [:]

            subscript(vertex: Int) -> Int? {
                get { values[vertex] }
                set { values[vertex] = newValue }
            }
        }

        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) in
            expanded.append(vertex)
            return [1]
        }
        let distances = SharedDistances()
        let result = graph.unweightedDistance(from: 0, to: 0, storingIn: distances)
        #expect(result == 0)
        #expect(distances.values == [0: 0])
        #expect(expanded.isEmpty)
    }

    @Test func freshDistanceMapsKeepTheirStorage() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        let distance = routes.unweightedDistance(from: 0, to: 2, storingIn: Distances(counter))
        let nearest = routes.unweightedDistance(fromAnyOf: [0, 1], to: 2, storingIn: Distances(counter))
        let single = routes.unweightedDistances(from: 0, storingIn: Distances(counter))
        let multiple = routes.unweightedDistances(fromAnyOf: [0, 2], storingIn: Distances(counter))
        #expect(distance == 2)
        #expect(nearest == 1)
        #expect(single[2] == 2)
        #expect(multiple[2] == 0)
        #expect(counter.copies == 0)
    }

    @Test func strategyFillsFreshStorageAndPreservesSavedMaps() {
        typealias Network = InlineGraph<Int, SimpleEdge<Int>>
        let routes = Network(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        let bfs = BreadthFirstSearch<Network>()
        let direct = bfs.shortestDistances(from: 0, in: routes, storingIn: Distances(counter))
        #expect(direct[2] == 2)

        func row<A: ShortestDistancesAlgorithm<Network, Int>>(_ strategy: A) -> Distances {
            strategy.shortestDistances(from: 0, in: routes, storingIn: Distances(counter), observation: nil)
        }
        #expect(row(bfs)[2] == 2)
        #expect(counter.copies == 0)

        let empty = Distances(counter)
        let filled = bfs.shortestDistances(from: 0, in: routes, storingIn: empty, observation: nil)
        #expect(filled[2] == 2)
        #expect(empty[2] == nil)
        #expect(counter.copies == 1)
    }

    @Test func strategyForwardsBothObserversAndKeepsOnlySettledLabels() {
        typealias Network = InlineGraph<Int, SimpleEdge<Int>>
        let routes = Network(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        var attached = 0
        var supplied = 0
        let limited = BreadthFirstSearch<Network>().stoppingAfterExpanding(1)
        let strategy = limited.observing { _ in attached += 1 }
        let partial = strategy.shortestDistances(
            from: 0,
            in: routes,
            storingIn: Distances(counter),
            observation: .init { _ in supplied += 1 }
        )
        #expect(attached > 0)
        #expect(supplied == attached)
        #expect(counter.copies == 0)
        #expect(partial[0] == 0)
        #expect(partial[1] == nil)
        var direct = Distances(counter)
        let complete = limited.shortestDistances(from: 0, in: routes, storingIn: &direct)
        #expect(!complete)
        #expect([0, 1, 2].map(direct) == [0, 1, 2].map(partial))
    }

    @Test func aRetainedMapKeepsItsOriginalValues() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        let empty = Distances(counter)
        let result = routes.unweightedDistances(from: 0, storingIn: empty)
        #expect(result[2] == 2)
        #expect(empty[0] == nil)
        #expect(empty[2] == nil)
        #expect(counter.copies == 1)
    }
}
