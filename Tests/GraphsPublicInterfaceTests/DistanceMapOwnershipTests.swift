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

    @Test func updatingPreservesUniqueStorageAndRetainedValues() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        let hops = Distances(counter).updating {
            routes.shortestDistances(from: 0, storingIn: &$0, using: .bfs())
        }
        #expect(hops[2] == 2)
        #expect(counter.copies == 0)

        let changed = hops.updating { $0[2] = 9 }
        #expect(changed[0] == 0)
        #expect(changed[2] == 9)
        #expect(hops[2] == 2)
        #expect(counter.copies == 1)
    }

    @Test func updatingCanRejectAnIncompleteSearch() {
        struct Incomplete: Error {}
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        #expect(throws: Incomplete.self) {
            _ = try routes.makeVertexMap(default: Int?.none).updating { hops in
                guard routes.shortestDistances(from: 0, storingIn: &hops, using: .bfs().stoppingAfterExpanding(1)) else {
                    throw Incomplete()
                }
            }
        }
    }

    @Test func throwingUpdateLeavesSharedWritesVisible() {
        struct Stop { let index: Int }
        final class Labels: MutablePropertyMap {
            var values = [0]
            subscript(stop: Stop) -> Int {
                get { values[stop.index] }
                set { values[stop.index] = newValue }
            }
        }
        struct Interrupted: Error {}
        let labels = Labels()
        let start = Stop(index: 0)
        #expect(throws: Interrupted.self) {
            _ = try labels.updating {
                $0[start] += 1
                throw Interrupted()
            }
        }
        #expect(labels[start] == 1)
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
