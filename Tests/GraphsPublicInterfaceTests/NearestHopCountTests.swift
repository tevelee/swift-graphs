import Graphs
import Testing

struct NearestHopCountTests {
    @Test func predicateGoalsCountHopsEvenWhenRoadsHaveCosts() {
        let roads = WeightedGraph<Int, UInt> {
            (0, 1, 9)
            (0, 2, 1)
            (2, 3, 1)
        }
        let clinic = { (stop: Int) in stop == 1 || stop == 3 }
        let single: (Int, (Int) -> Bool) -> Int? = roads.shortestDistance(from:until:)
        let nearest: ([Int], (Int) -> Bool) -> Int? = roads.shortestDistance(fromAnyOf:until:)
        #expect(single(0, clinic) == 1)
        #expect(nearest([0, 2], clinic) == 1)
        #expect(roads.shortestDistance(from: 1, until: clinic) == 0)
        #expect(roads.shortestDistance(from: 0, until: { $0 == 4 }) == nil)
        #expect(roads.shortestDistance(fromAnyOf: [], until: clinic) == nil)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(roads.shortestDistance(from: 0, until: clinic, weight: .value) == 2)
        #endif
    }

    @Test func predicateStopsBeforeLaterSourcesOrEdges() {
        var reads: [Int] = []
        var goals: [Int] = []
        func read(_ vertex: Int) -> Int {
            reads.append(vertex)
            return vertex
        }
        func matches(_ vertex: Int) -> Bool {
            goals.append(vertex)
            return vertex == 2
        }
        let graph = LazyIncidenceGraph { (_: Int) in [1, 1, 2, 3].lazy.map(read) }
        let starts = AnyIterator([0, 0, 2, 3].lazy.map(read).makeIterator())
        #expect(graph.shortestDistance(fromAnyOf: starts, until: matches) == 0)
        #expect(reads == [0, 0, 2])
        #expect(goals == [0, 2])
        reads.removeAll()
        goals.removeAll()
        #expect(graph.shortestDistance(from: 0, until: matches) == 1)
        #expect(reads == [1, 1, 2])
        #expect(goals == [0, 1, 2])
    }

    @Test(arguments: [false, true])
    func cancellingAMatchingPredicateDiscardsItsDistance(severalSources: Bool) async throws {
        try await Task {
            let roads = try InlineGraph(edges: [(0, 1), (0, 2), (3, 1)]).withTaskCancellation { $0 }
            var tested: [Int] = []
            func matches(_ vertex: Int) -> Bool {
                tested.append(vertex)
                guard vertex == 1 else { return false }
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            if severalSources {
                #expect(roads.shortestDistance(fromAnyOf: [0, 3], until: matches) == nil)
                #expect(tested == [0, 3, 1])
            } else {
                #expect(roads.shortestDistance(from: 0, until: matches) == nil)
                #expect(tested == [0, 1])
            }
        }.value
    }

    @Test func repeatableSourcesStartIndependentSearches() {
        var reads: [Int] = []
        let roots = [0, 3].lazy.map { vertex in
            reads.append(vertex)
            return vertex
        }
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        #expect(reads.isEmpty)
        #expect(graph.shortestDistance(fromAnyOf: roots, to: 0) == 0)
        #expect(reads == [0])
        #expect(graph.shortestPath(fromAnyOf: roots, to: 2)?.vertices == [3, 2])
        #expect(reads == [0, 0, 3])
        let visits = graph.search(fromAnyOf: roots, using: .bfs())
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
        let hops = graph.shortestDistance(fromAnyOf: roots, to: 3, storingIn: &distances.propertyMap)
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
        #expect(reads.isEmpty)
        let hops = graph.shortestDistance(fromAnyOf: AnyIterator(roots.makeIterator()), to: 0, storingIn: &distances)
        #expect(hops == 0)
        #expect(reads == [2, 2, 0])
        #expect(distances[2] == 0 && distances[0] == 0 && distances[1] == nil)
    }

    @Test func emptySourcesAndUnreachableGoalsHaveNoDistance() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 3)])
        var distances: [Int: Int] = [:]
        #expect(graph.shortestDistance(fromAnyOf: [], to: 2, storingIn: &distances.propertyMap) == nil)
        #expect(distances.isEmpty)
        #expect(graph.shortestDistance(fromAnyOf: [0, 1], to: 3, storingIn: &distances.propertyMap) == nil)
        #expect(distances == [0: 0, 1: 0, 2: 1])
        #expect(graph.shortestDistance(fromAnyOf: [0, 1], to: 2) == 1)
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
        var hops = Hops()
        #expect(graph.shortestDistance(fromAnyOf: starts, to: end, storingIn: &hops) == 1)
        #expect(hops.values == [0, 0, 1])
        var direct = Hops()
        #expect(graph.shortestDistance(fromAnyOf: starts, to: end, storingIn: &direct) == 1)
        #expect(direct.values == hops.values)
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
            let hops = graph.shortestDistance(fromAnyOf: roots, to: 1, storingIn: &distances.propertyMap)
            #expect(hops == nil)
            #expect(reads == limit)
            #expect(distances == (limit == 0 ? [:] : [0: 0]))
        }.value
    }
}
