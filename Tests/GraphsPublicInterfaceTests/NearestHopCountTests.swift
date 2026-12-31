import Graphs
import Testing

struct NearestHopCountTests {
    @Test func repeatableSourcesStartIndependentSearches() {
        var reads: [Int] = []
        let roots = [0, 3].lazy.map { vertex in
            reads.append(vertex)
            return vertex
        }
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let query = graph.fromAnyOf(roots)
        #expect(reads.isEmpty)
        #expect(query.unweightedDistance(to: 0) == 0)
        #expect(reads == [0])
        #expect(query.shortestPath(to: 2)?.vertices == [3, 2])
        #expect(reads == [0, 0, 3])
        let visits = query.search(using: .bfs())
        #expect(reads == [0, 0, 3, 0, 3])
        #expect(visits.map(\.currentVertex) == [0, 3, 1, 2])
        #expect(visits.map(\.currentVertex) == [0, 3, 1, 2])
        #expect(reads == [0, 0, 3, 0, 3])
    }

    @Test func firstDiscoveryStopsBeforeTheRestOfTheRow() {
        var expanded: [Int] = []
        var read: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) in
            expanded.append(vertex)
            return [[1], [3], [3, 4], [], []][vertex].lazy.map { neighbor in
                read.append(neighbor)
                return neighbor
            }
        }
        let roots = AnyIterator([0, 0, 2].makeIterator())
        var distances: [Int: Int] = [:]
        let hops = graph.fromAnyOf(roots).unweightedDistance(to: 3, storingIn: &distances.propertyMap)
        #expect(hops == 1)
        #expect(expanded == [0, 2])
        #expect(read == [1, 3])
        #expect(distances == [0: 0, 2: 0, 1: 1, 3: 1])
    }

    @Test func destinationAmongSourcesStopsEvenASinglePassSequence() {
        var reads: [Int] = []
        let roots = [2, 2, 0, 1].lazy.map { vertex in
            reads.append(vertex)
            return vertex
        }
        let graph = InlineGraph(edges: [(0, 1), (2, 0)])
        var distances = IndexedPropertyMap(count: 3, repeating: Int?.none)
        let query = graph.fromAnyOf(AnyIterator(roots.makeIterator()))
        #expect(reads.isEmpty)
        let hops = query.unweightedDistance(to: 0, storingIn: &distances)
        #expect(hops == 0)
        #expect(reads == [2, 2, 0])
        #expect(distances[2] == 0 && distances[0] == 0 && distances[1] == nil)
    }

    @Test func emptySourcesAndUnreachableGoalsHaveNoDistance() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 3)])
        var distances: [Int: Int] = [:]
        #expect(graph.fromAnyOf([]).unweightedDistance(to: 2, storingIn: &distances.propertyMap) == nil)
        #expect(distances.isEmpty)
        #expect(graph.fromAnyOf([0, 1]).unweightedDistance(to: 3, storingIn: &distances.propertyMap) == nil)
        #expect(distances == [0: 0, 1: 0, 2: 1])
        #expect(graph.fromAnyOf([0, 1]).unweightedDistance(to: 2) == 1)
    }

    @Test func callerStorageNeedsOnlyEquatableVertices() {
        struct Stop: Equatable { let index: Int }
        struct Hops: MutablePropertyMap {
            var values: [Int?] = [nil, nil, nil]
            subscript(stop: Stop) -> Int? {
                get { values[stop.index] }
                set { values[stop.index] = newValue }
            }
        }
        let graph = LazyIncidenceGraph { (stop: Stop) in [Stop(index: (stop.index + 1) % 3)] }
        let starts = [Stop(index: 0), Stop(index: 1)]
        let end = Stop(index: 2)
        #expect(graph.fromAnyOf(starts).unweightedDistance(to: end, storingIn: Hops()) == 1)
        var hops = Hops()
        #expect(graph.fromAnyOf(starts).unweightedDistance(to: end, storingIn: &hops) == 1)
        #expect(hops.values == [0, 0, 1])
    }

    @Test(arguments: [0, 2])
    func cancellingWhileReadingRootsStopsAtTheInterruptedElement(after limit: Int) async throws {
        try await Task {
            let graph = try InlineGraph(edges: [(0, 1), (1, 2)]).withTaskCancellation { $0 }
            var reads = 0
            let roots = (0 ... 2).lazy.map { vertex in
                reads += 1
                if reads == limit { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
            if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            var distances: [Int: Int] = [:]
            let hops = graph.fromAnyOf(roots).unweightedDistance(to: 1, storingIn: &distances.propertyMap)
            #expect(hops == nil)
            #expect(reads == limit)
            #expect(distances == (limit == 0 ? [:] : [0: 0]))
        }.value
    }
}
