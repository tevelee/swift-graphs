import Graphs
import Testing

struct UniqueElementsOperationCountTests {
    private final class Counter {
        var hashes = 0
        var comparisons = 0
    }

    private struct Stop: Hashable {
        let id: Int
        let counter: Counter

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.counter.comparisons += 1
            return lhs.id == rhs.id
        }

        func hash(into hasher: inout Hasher) {
            counter.hashes += 1
            hasher.combine(id)
        }
    }

    private struct Stops: VertexListGraph {
        typealias VertexDescriptor = Stop
        typealias EdgeDescriptor = Int
        let listed: UniqueElements<Stop>
        var vertexCount: Int { listed.count }
        func vertices() -> UniqueElements<Stop> { listed }
    }

    private let counter = Counter()
    private let graph: Stops

    init() {
        let counter = counter
        graph = Stops(listed: UniqueElements((0 ..< 1_000).map { Stop(id: $0, counter: counter) }))
        counter.hashes = 0
        counter.comparisons = 0
    }

    @Test func collectingListedVerticesHashesNoneAgain() {
        #expect(UniqueElements(graph.vertices()).count == 1_000)
        #expect(graph.vertexIndex().descriptors.count == 1_000)
        #expect(counter.hashes == 0)
    }

    @Test func anArrayOfListedVerticesSharesTheirStorage() {
        let listed = graph.vertices()
        let copy = Array(listed)
        #expect(copy.withUnsafeBufferPointer(\.baseAddress) == listed.withContiguousStorageIfAvailable(\.baseAddress))
    }

    @Test func genericLookupsUseTheHashTable() {
        func positions<Listed: BidirectionalCollection>(of element: Listed.Element, in listed: Listed) -> [Listed.Index?]
        where Listed.Element: Equatable {
            [listed.firstIndex(of: element), listed.lastIndex(of: element), listed.contains(element) ? listed.startIndex : nil]
        }
        #expect(positions(of: Stop(id: 500, counter: counter), in: graph.vertices()) == [500, 500, 0])
        #expect(positions(of: Stop(id: -1, counter: counter), in: graph.vertices()) == [nil, nil, nil])
        // Only elements in neighboring slots of the table are compared.
        #expect(counter.comparisons < 100)
    }
}
