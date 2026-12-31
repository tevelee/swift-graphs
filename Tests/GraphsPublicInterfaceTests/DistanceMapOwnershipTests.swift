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
        var distances = SharedDistances()
        let result = graph.shortestDistance(from: 0, to: 0, storingIn: &distances)
        #expect(result == 0)
        #expect(distances.values == [0: 0])
        #expect(expanded.isEmpty)
    }

    @Test func freshDistanceMapsKeepTheirStorage() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        var point = Distances(counter)
        var nearest = Distances(counter)
        var single = Distances(counter)
        var multiple = Distances(counter)
        let distance = routes.shortestDistance(from: 0, to: 2, storingIn: &point)
        let closest = routes.fromAnyOf([0, 1]).shortestDistance(to: 2, storingIn: &nearest)
        routes.shortestDistances(from: 0, storingIn: &single)
        routes.fromAnyOf([0, 2]).shortestDistances(storingIn: &multiple)
        #expect(distance == 2 && point[2] == 2)
        #expect(closest == 1 && nearest[2] == 1)
        #expect(single[2] == 2)
        #expect(multiple[2] == 0)
        #expect(counter.copies == 0)
    }

    @Test func aRetainedMapKeepsItsOriginalValues() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        let counter = Counter()
        let empty = Distances(counter)
        var result = empty
        routes.shortestDistances(from: 0, storingIn: &result)
        #expect(result[2] == 2)
        #expect(empty[0] == nil)
        #expect(empty[2] == nil)
        #expect(counter.copies == 1)
    }

    @Test func tabulatingReusesFreshStorageAndPreservesSavedDistances() {
        let counter = Counter()
        let hops = Distances(counter).tabulating(0 ... 3) { stop, read in
            stop == 0 ? 0 : (read(stop - 1) ?? 0) + 1
        }
        #expect(hops[3] == 3)
        #expect(counter.copies == 0)

        let shortcut = hops.tabulating([2, 3]) { stop, read in
            stop == 2 ? 1 : (read(stop - 1) ?? 0) + 1
        }
        #expect(hops[3] == 3)
        #expect(shortcut[3] == 2)
        #expect(counter.copies == 1)
    }
}
