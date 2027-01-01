import Graphs
import Testing

struct TreeRerootingTests {
    @Test func distanceSumsKeepAnExactMaximumAndRejectOverflowAwayFromTheRoot() {
        // Each leaf is one hop from the root and two hops from every other leaf.
        let star = LazyTree(root: 0) { $0 == 0 ? 1 ..< 130 : 0 ..< 0 }.indexed(throughDepth: 1)
        let exact = star.filterVertices { $0 <= 128 }
        let totals = exact.distanceSums(as: UInt8.self)
        #expect(totals.count == 129)
        #expect(totals[0] == 128)
        #expect(totals[1] == .max)
        #expect(star.distanceSums(as: UInt8.self).isEmpty)
        #expect(star.filterEdges { _ in true }.distanceSums(as: UInt8.self).isEmpty)
        #expect(star.distanceSums(as: UInt16.self)[1] == 257)
    }

    @Test func distanceSumsDiscardEveryComponentWhenOneTotalDoesNotFit() throws {
        // The isolate comes first. The last vertex of the path is 16 hops from its root.
        let links = WeightedGraph<Int, Int>(vertices: Array(0 ... 17)) {
            for vertex in 1 ..< 17 { (vertex, vertex + 1, 1) }
        }.undirected()
        let forest = try #require(links.forest())
        let tree = try #require(forest.tree(containing: 1))
        let rooted = try #require(tree.rooted(at: 1))
        #expect(rooted.distanceSums(as: Int8.self).isEmpty)
        #expect(tree.distanceSums(as: Int8.self).isEmpty)
        #expect(forest.distanceSums(as: Int8.self).isEmpty)
        #expect(rooted.filterEdges { _ in true }.distanceSums(as: Int8.self).isEmpty)
        let totals = forest.distanceSums(as: UInt8.self)
        #expect(totals.count == 18)
        #expect(totals[0] == 0)
        #expect(totals[1] == 136)
        #expect(totals[17] == 136)
    }

    @Test func indexedDistanceSumsDiscardCancellationDuringResultHashing() async throws {
        final class Vertex: Hashable {
            var cancel = false
            func hash(into hasher: inout Hasher) {
                if cancel { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(ObjectIdentifier(self))
            }
            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        }
        try await Task {
            let root = Vertex()
            let leaf = Vertex()
            let graph = WeightedGraph<Vertex, Int> { (root, leaf, 1) }
            let tree = try #require(try graph.withTaskCancellation { $0.rooted(at: root) })
            #expect(tree.distanceSums(as: UInt.self) == [root: 1, leaf: 1])
            leaf.cancel = true
            #expect(tree.distanceSums(as: UInt.self).isEmpty)
            #expect(!tree.undirectedEccentricities().isComplete)
            #expect(Task.isCancelled)
        }.value
    }

    @Test func cancellationStopsAtEveryRerootingCallback() async throws {
        func run<G: RootedForest & TopologicallyOrderedGraph>(_ graph: G, stop: Int?) -> (calls: Int, sizes: [Int: Int])
        where G.VertexDescriptor == Int {
            var calls = 0
            func tick() {
                calls += 1
                if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }
            let sizes = graph.rerootedValues(
                initial: { _ in
                    tick()
                    return 1
                },
                combining: { lhs, rhs in
                    tick()
                    return lhs + rhs
                },
                across: { value, _ in
                    tick()
                    return value
                }
            )
            return (calls, sizes)
        }

        let control = run(StreamingForest(), stop: nil)
        #expect(control.sizes == [0: 4, 1: 4, 2: 4, 3: 4, 4: 1])
        for stop in 1 ... control.calls {
            let result = try await Task {
                let view = try StreamingForest().withTaskCancellation { $0 }
                return run(view, stop: stop)
            }.value
            #expect(result.calls == stop)
            #expect(result.sizes.isEmpty)
        }
        let plain = await Task { run(StreamingForest(), stop: 1) }.value
        #expect(plain.sizes == control.sizes)
    }

    @Test func cancellationDiscardsTheFinalSubtree() async throws {
        for cancelInSeed in [true, false] {
            let result = try await Task {
                let view = try StreamingForest().withTaskCancellation { $0 }
                return view.subtreeValues(
                    initial: { vertex in
                        if cancelInSeed && vertex == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                        return 1
                    },
                    combining: { total, edge, child in
                        total += child
                        if !cancelInSeed && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                )
            }.value
            #expect(result.isEmpty)
        }
    }

    private final class StreamingForest: RootedForest, TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let topologicalOrder = 0 ..< 5
        private let rows = [[2, 1], [3], [], [], []].map { AnyIterator($0.makeIterator()) }
        var reads = Array(repeating: 0, count: 5)
        var endpoints = 0

        func vertices() -> Range<Int> { topologicalOrder }
        func outDegree(of vertex: Int) -> Int { [2, 1, 0, 0, 0][vertex] }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            reads[vertex] += 1
            return rows[vertex]
        }

        func source(of edge: Int) -> Int? { edge == 3 ? 1 : 0 }

        func destination(of edge: Int) -> Int? {
            endpoints += 1
            return edge
        }
    }

    @Test func rerootingConsumesEachChildSequenceOnce() {
        let forest = StreamingForest()
        let orders = forest.rerootedValues(initial: { [$0] }, combining: +, across: { values, _ in values })
        #expect(orders == [0: [0, 2, 1, 3], 1: [1, 0, 2, 3], 2: [2, 0, 1, 3], 3: [3, 1, 0, 2], 4: [4]])
        #expect(forest.reads == [1, 1, 1, 1, 1])
        #expect(forest.endpoints == 3)
        #expect(StreamingForest().distanceSums() == [0: 4, 1: 4, 2: 6, 3: 6, 4: 0])
    }

    private struct Totals {
        let count: Int
        let cost: Int

        static func + (lhs: Self, rhs: Self) -> Self {
            Self(count: lhs.count + rhs.count, cost: lhs.cost + rhs.cost)
        }
    }

    @Test func weightedTotalsAgreeWithAnIndependentWalkFromEveryRoot() throws {
        // Every parent assignment where each parent has a smaller number.
        for seed in 0 ..< 720 {
            var code = seed
            var neighbors = Array(repeating: [(Int, Int)](), count: 7)
            var graph = WeightedGraph<Int, Int>(vertices: Array(0 ..< 7)) {}
            for child in 1 ... 6 {
                let parent = code % child
                code /= child
                let weight = child - 3
                graph.addEdge(from: parent, to: child, value: weight)
                neighbors[parent].append((child, weight))
                neighbors[child].append((parent, weight))
            }
            let tree = try #require(graph.rooted(at: 0))
            let totals = tree.rerootedValues(
                initial: { _ in Totals(count: 1, cost: 0) },
                combining: +,
                across: { value, edge in
                    Totals(count: value.count, cost: value.cost + value.count * tree[edge])
                }
            )
            let distances = tree.undirectedEccentricities()
            for source in 0 ... 6 {
                var pending = [(source, -1, 0, 0)]
                var total = 0
                var farthest = 0
                while let (vertex, previous, cost, hops) = pending.popLast() {
                    total += cost
                    farthest = max(farthest, hops)
                    for (neighbor, weight) in neighbors[vertex] where neighbor != previous {
                        pending.append((neighbor, vertex, cost + weight, hops + 1))
                    }
                }
                #expect(totals[source]?.cost == total, "seed \(seed), source \(source)")
                #expect(distances.values[source] == .finite(farthest), "seed \(seed), source \(source)")
            }
        }
    }

    @Test func rerootingNeverCombinesDifferentComponents() {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
        let forest = tree.filterEdges { $0.destination != 2 && $0.destination != 7 }
        let sizes = forest.rerootedValues(initial: { _ in 1 }, combining: +, across: { count, _ in count })
        #expect(sizes == [1: 3, 2: 3, 3: 3, 4: 3, 5: 3, 6: 3, 7: 1])
        #expect(forest.distanceSums() == [1: 3, 2: 2, 3: 2, 4: 3, 5: 3, 6: 3, 7: 0])
        #expect(tree.filterVertices { _ in false }.distanceSums().isEmpty)
    }

    @Test func unrootedQueriesAgreeWithEveryOrientation() throws {
        let links = WeightedGraph<Int, Int> {
            (1, 0, 3)
            (2, 1, 4)
            (1, 3, 5)
            (3, 4, 6)
        }.undirected()
        let tree = try #require(links.tree())
        let costs = tree.rerootedValues(initial: { _ in 0 }, combining: max, across: { $0 + tree[$1] })
        #expect(costs == [0: 14, 1: 11, 2: 15, 3: 9, 4: 15])
        let hops = tree.eccentricities()
        #expect(hops.radius == .finite(2) && hops.diameter == .finite(3))
        for vertex in tree.vertices() {
            let rooted = try #require(tree.rooted(at: vertex))
            #expect(rooted.undirectedEccentricities().values == hops.values)
            #expect(rooted.distanceSums() == tree.distanceSums())
        }
    }

    @Test func respectsOrderAndSubtreeBoundaries() throws {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 3)
        let branch = try #require(tree.subtree(rootedAt: 3))
        let orders = branch.rerootedValues(initial: { [$0] }, combining: +, across: { values, _ in values })
        #expect(orders[3] == [3, 6, 12, 13, 7, 14, 15])
        #expect(orders[13] == [13, 6, 3, 7, 14, 15, 12])
        #expect(orders[7] == [7, 3, 6, 12, 13, 14, 15])
        let distances = branch.undirectedEccentricities()
        #expect(distances.isComplete)
        #expect(distances.radius == .finite(2))
        #expect(distances.diameter == .finite(4))
        let singleton = try #require(branch.subtree(rootedAt: 14))
        #expect(singleton.undirectedEccentricities().values == [14: .finite(0)])
    }

    @Test func wideTreesUseLinearWork() {
        let width = 4096
        let tree = LazyTree(root: 0) { $0 == 0 ? 1 ..< (width + 1) : 0 ..< 0 }.indexed()
        var seeds = 0
        var crossings = 0
        var merges = 0
        let sizes = tree.rerootedValues(
            initial: { _ in
                seeds += 1
                return 1
            },
            combining: { lhs, rhs in
                merges += 1
                return lhs + rhs
            },
            across: { value, _ in
                crossings += 1
                return value
            }
        )
        #expect(sizes.count == width + 1 && sizes.values.allSatisfy { $0 == width + 1 })
        #expect(seeds == width + 1 && crossings == 2 * width)
        #expect(merges <= 5 * width)
    }

    @Test func optionalContributionsAndThrowingCallbacks() {
        enum Stop: Error { case requested }
        let tree = LazyTree(root: 0) { [$0 + 1] }.indexed(throughDepth: 2)
        let labels: [Int: Int?] = tree.rerootedValues(initial: { $0 == 1 ? 1 : nil }, combining: { $0 ?? $1 }, across: { value, _ in value })
        #expect(labels.count == 3 && labels.values.allSatisfy { $0 == 1 })
        #expect(throws: Stop.self) {
            try tree.rerootedValues(initial: { _ in 0 }, combining: +, across: { _, _ in throw Stop.requested })
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension TreeRerootingTests {
        @Test func spanningResultsSupportComponentAndWholeTreeMeasures() throws {
            let roads = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3]) {
                (1, 0, 3)
                (1, 2, 2)
                (0, 2, 9)
            }.undirected()
            let forest = roads.minimumSpanningForest(weight: .value)
            #expect(forest.distanceSums() == [0: 3, 1: 2, 2: 3, 3: 0])
            let longest = forest.rerootedValues(initial: { _ in 0 }, combining: max, across: { $0 + forest[$1] })
            #expect(longest == [0: 5, 1: 3, 2: 5, 3: 0])
            let tree = try #require(roads.minimumSpanningTree(using: .prim(weight: .value).startingAt(1)))
            #expect(tree.eccentricities().isComplete)
            #expect(tree.eccentricities().diameter == .finite(2))
            #expect(tree.eccentricities().radius == .finite(1))
            #expect(tree.distanceSums() == [0: 3, 1: 2, 2: 3])
            #expect(tree.distanceSums() == tree.rooted(at: 0)?.distanceSums())
        }
    }
#endif
