import Graphs
import Testing

struct SettledPathMemoizationTests {
    @Test(arguments: [nil, 1, 3] as [Int?])
    func aTemporaryMissCannotReplaceTheOuterResult(capacity: Int?) {
        var inspect: (() -> Void)?
        var examined: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let search = graph.search(
            from: 0,
            using: .bfs().observing(.vertexExamined) { vertex in
                examined.append(vertex)
                if vertex == 1 { inspect?() }
            }
        ).settledPaths()
        var reads: [Int] = []
        let paths = search.paths().observingReads { vertex, _ in reads.append(vertex) }.memoized(capacity: capacity)
        let distances = search.memoized(capacity: capacity)
        inspect = { [weak paths, weak distances] in
            #expect(paths?[2] == nil)
            #expect(distances?[2] == nil)
        }

        #expect(paths[2]?.vertices == [0, 1, 2])
        #expect(paths[2]?.vertices == [0, 1, 2])
        #expect(distances[2] == 2)
        #expect(reads == [2, 2])
        #expect(examined == [0, 1, 2])

        // Exhaustion gives a permanent miss, so this lookup is still cached.
        #expect(paths[9] == nil)
        #expect(paths[9] == nil)
        #expect(reads == [2, 2, 9])
    }

    @Test func aNestedMissDoesNotEvictASettledPath() {
        var inspect: (() -> Void)?
        var reads: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let search = graph.search(
            from: 0,
            using: .bfs().observing(.vertexExamined) { vertex in
                if vertex == 1 { inspect?() }
            }
        ).settledPaths()
        let paths = search.paths().observingReads { vertex, _ in reads.append(vertex) }.memoized(capacity: 1)
        #expect(paths[0]?.vertices == [0])
        inspect = { [weak paths] in
            #expect(paths?[2] == nil)
            #expect(paths?[0]?.vertices == [0])
        }
        #expect(search[1] == 1)
        #expect(paths[0]?.vertices == [0])
        #expect(reads == [0, 2])
        #expect(paths[2]?.vertices == [0, 1, 2])
        #expect(reads == [0, 2, 2])
    }

    @Test func transformedFallbacksAreRetriedAfterTheSearchAdvances() {
        var inspect: (() -> Void)?
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let search = graph.search(
            from: 0,
            using: .bfs().observing(.vertexDiscovered) { vertex in
                if vertex == 0 { inspect?() }
            }
        ).settledPaths()
        let defaults = DictionaryPropertyMap<Int, Int>(defaultValue: -1)
        let lengths = search.paths().mapValues { $0?.edges.count ?? -1 }
            .pullback { (key: String) in Int(key)! }.memoized().memoized()
        let overrides = defaults.overriding(search).memoized()
        let sum = defaults.combining(search) { $0 + ($1 ?? 0) }.memoized()
        inspect = { [weak lengths, weak overrides, weak sum] in
            #expect(lengths?["2"] == -1)
            #expect(overrides?[2] == -1)
            #expect(sum?[2] == -1)
        }

        #expect(search[1] == 1)
        #expect(lengths["2"] == 2)
        #expect(overrides[2] == 2)
        #expect(sum[2] == 1)
    }
}

extension SettledPathMemoizationTests {
    private enum Hops: VertexProperty, EdgeProperty { static let defaultValue = -1 }
    private enum Zone: VertexProperty, EdgeProperty { static let defaultValue = 0 }

    @Test(arguments: [nil, 1, 3] as [Int?])
    func computedPropertyMapsRetryTemporaryBaseValues(capacity: Int?) {
        var inspect: (() -> Void)?
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let routes = graph.search(
            from: 0,
            using: .bfs().observing(.vertexExamined) { vertex in
                if vertex == 1 { inspect?() }
            }
        ).settledPaths()

        var reads: [Int] = []
        let distances = routes.observingReads { vertex, _ in reads.append(vertex) }
        let stops = distances.mapValues { distance in
            var stop = VertexPropertyValues()
            stop[Hops.self] = distance ?? -1
            return stop
        }
        let links = distances.mapValues { distance in
            var link = EdgePropertyValues()
            link[Hops.self] = distance ?? -1
            return link
        }
        let vertices = ComputedVertexPropertyMap<_, Zone>(base: stops) { $0 }.memoized(capacity: capacity)
        let edges = ComputedEdgePropertyMap<_, Zone>(base: links) { $0 }.memoized(capacity: capacity)
        inspect = { [weak vertices, weak edges] in
            #expect(vertices?[2][Hops.self] == -1)
            #expect(edges?[2][Hops.self] == -1)
        }

        #expect(routes[2] == 2)
        #expect(reads == [2, 2])
        #expect(vertices[2][Hops.self] == 2)
        #expect(edges[2][Hops.self] == 2)
        #expect(vertices[2][Zone.self] == 2)
        #expect(edges[2][Zone.self] == 2)
        #expect(reads == [2, 2, 2, 2])
    }
}

extension SettledPathMemoizationTests {
    @Test(arguments: [nil, 1, 3] as [Int?])
    func bindingAnEdgeCostPreservesTheMapsMemoizationRule(capacity: Int?) {
        var inspect: (() -> Void)?
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let routes = graph.search(
            from: 0,
            using: .bfs().observing(.vertexExamined) { vertex in
                if vertex == 1 { inspect?() }
            }
        ).settledPaths()

        var reads = 0
        let last = SimpleEdge(source: 1, destination: 2)
        let hops = routes.pullback { (edge: SimpleEdge<Int>) in edge.destination }
            .mapValues { $0 ?? 99 }
            .observingReads { _, _ in reads += 1 }
        let costs = graph.costs(.map(hops)).memoized(capacity: capacity)
        let weights = graph.costs(.nonnegative(.map(hops))).memoized(capacity: capacity)
        inspect = { [weak costs, weak weights] in
            #expect(costs?[last] == 99)
            #expect(weights?[last] == Nonnegative(99))
        }

        #expect(routes[2] == 2)
        #expect(reads == 2)
        for _ in 0 ..< 2 {
            #expect(costs[last] == 2)
            #expect(weights[last] == Nonnegative(2))
        }
        #expect(reads == 4)
    }

    @Test(arguments: [nil, 1, 3] as [Int?])
    func projectingACostRetriesTemporaryMisses(capacity: Int?) throws {
        var inspect: (() -> Void)?
        let roads = InlineGraph(edges: [(0, 1), (1, 2)]).indexingIncomingEdges()
        let routes = roads.search(
            from: 0,
            using: .bfs().observing(.vertexExamined) { vertex in
                if vertex == 1 { inspect?() }
            }
        ).settledPaths()

        var reads = 0
        let hops = routes.pullback { (edge: SimpleEdge<Int>) in edge.destination }
            .mapValues { $0 ?? 99 }
            .observingReads { _, _ in reads += 1 }
        let walk = roads.undirected()
        let back = try #require(walk.outgoingEdges(of: 2).first { _ in true })
        let projected = walk.costFromBase(.map(hops))
        let costs = walk.costs(projected).memoized(capacity: capacity)
        inspect = { [weak costs] in
            #expect(costs?[back] == 99)
        }

        #expect(routes[2] == 2)
        #expect(reads == 1)
        #expect(costs[back] == 2)
        #expect(costs[back] == 2)
        #expect(reads == 2)
    }
}
