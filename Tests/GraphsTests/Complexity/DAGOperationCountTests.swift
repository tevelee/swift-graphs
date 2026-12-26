import Graphs
import Testing

struct DAGOperationCountTests {
    // All these fixtures use vertex IDs in topological order, including the disconnected chain.
    private static let families: [GraphFamily] = [.star, .chain, .parallel, .diamonds, .disconnected]

    private final class Ordered: TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let base: CountedGraph
        var visits: [Int] = []

        init(_ base: CountedGraph) { self.base = base }

        var topologicalOrder: LazyMapCollection<Range<Int>, Int> {
            base.adjacency.indices.lazy.map { vertex in
                self.visits.append(vertex)
                return vertex
            }
        }

        var vertexCount: Int { base.vertexCount }
        func vertices() -> CountedSequence<Int> { base.vertices() }
        func outgoingEdges(of vertex: Int) -> CountedSequence<Int> { base.outgoingEdges(of: vertex) }
        func outDegree(of vertex: Int) -> Int { base.outDegree(of: vertex) }
        func source(of edge: Int) -> Int? { base.source(of: edge) }
        func destination(of edge: Int) -> Int? { base.destination(of: edge) }

        func checkPass(rows: Range<Int>, seeded: Bool = false) {
            let order = Array(base.adjacency.indices)
            #expect(visits == (seeded ? order + order : order))
            #expect(base.localOnly)
            #expect(base.rows == Array(rows))
            #expect(base.degrees.isEmpty)
            let once = base.sequences.allSatisfy(\.consumedOnce)
            #expect(once)
            #expect(base.destinations == rows.flatMap { base.adjacency[$0] })
        }
    }

    @Test(arguments: families, [1, 8, 16])
    func propagationUsesOneUpdatePerIncidence(_ family: GraphFamily, size: Int) {
        let graph = Ordered(family.make(size: size).graph)
        let vertices = graph.base.adjacency.indices
        var labels = CountedMap(0)
        var extended: [Int] = []
        var merges = 0
        let complete = graph.propagate(
            storingIn: &labels,
            along: { depth, edge in
                extended.append(edge)
                return depth + 1
            },
            combining: { current, candidate in
                merges += 1
                return max(current, candidate)
            }
        )
        #expect(complete)
        graph.checkPass(rows: vertices)
        #expect(extended == graph.base.destinations)
        #expect(merges == graph.base.arcs.count)
        #expect(labels.reads.count == vertices.count + merges)
        #expect(labels.writes == extended.map { graph.base.arcs[$0].1 })

        let other = Ordered(family.make(size: size).graph)
        var seeds: [Int] = []
        let depths = other.propagated(
            initial: { vertex in
                seeds.append(vertex)
                return 0
            },
            along: { depth, _ in depth + 1 },
            combining: max
        )
        other.checkPass(rows: vertices, seeded: true)
        #expect(seeds == Array(vertices))
        #expect(depths == Dictionary(uniqueKeysWithValues: vertices.map { ($0, labels.values[$0] ?? 0) }))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func filteredOrderDoesNotScanToEstimateCapacity() {
            let graph = Ordered(GraphFamily.star.make(size: 128).graph)
            let empty = graph.filterVertices { _ in false }
            let labels = empty.propagated(initial: { _ in 0 }, along: { value, _ in value }, combining: max)
            #expect(labels?.isEmpty == true)
            #expect(graph.visits.count <= 2 * graph.base.adjacency.count)
        }

        private final class Counter { var hashes = 0 }
        private struct Key: Hashable {
            let id: Int
            let counter: Counter

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                counter.hashes += 1
                hasher.combine(id)
            }
        }

        @Test(arguments: [false, true])
        func criticalEdgesUpdateOneLabelPerIncidence(tied: Bool) throws {
            let counter = Counter()
            let source = Key(id: 0, counter: counter)
            let target = Key(id: 1, counter: counter)
            let size = 64
            var graph = KeyedGraph<Key, Int, Int>(vertices: 0 ..< 2) { Key(id: $0, counter: counter) }
            for index in 0 ..< size { graph.addEdge(from: source, to: target, value: index) }
            let dag = try #require(graph.acyclicView())

            // Compare updates to an existing label, excluding insertion and reconstruction.
            var labels = [target: 0]
            counter.hashes = 0
            for _ in 1 ..< size - 1 { labels[target, default: 0] += 1 }
            let budget = counter.hashes

            var costs = 0
            var hashes = 0
            let critical = try #require(
                dag.longestPathSubgraph(
                    from: source,
                    to: target,
                    weight: .init { _, _ in
                        if costs == 1 { counter.hashes = 0 }
                        hashes = counter.hashes
                        costs += 1
                        return tied ? 1 : costs
                    }
                )
            )
            #expect(costs == size)
            #expect(hashes <= budget)
            #expect(critical.edgeCount == (tied ? size : 1))
        }

        @Test func seedingAStoredOrderDoesNotRehashEarlierLabels() throws {
            let counter = Counter()
            let graph = KeyedGraph<Key, Int, Int>(vertices: 0 ..< 256) { Key(id: $0, counter: counter) }
            let dag = try #require(graph.acyclicView())
            // The final seed observes all insertions except its own, before any edge or label reads.
            var reserved = [Key: Int](minimumCapacity: dag.vertexCount)
            counter.hashes = 0
            for key in dag.topologicalOrder.dropLast() { reserved[key] = key.id }
            let budget = counter.hashes

            counter.hashes = 0
            var hashes = 0
            let labels = dag.propagated(
                initial: { key in
                    hashes = counter.hashes
                    return key.id
                },
                along: { value, _ in value },
                combining: max
            )
            #expect(labels?.count == reserved.count + 1)
            #expect(hashes <= budget)
        }

        @Test(arguments: families, [1, 8, 16])
        func countingCriticalPathsReusesTheDistancePass(_ family: GraphFamily, size: Int) throws {
            let (base, reached) = family.make(size: size)
            let graph = Ordered(base)
            let target = reached.upperBound - 1
            var costs: [Int] = []
            let critical = try #require(
                graph.longestPathSubgraph(
                    from: 0,
                    to: target,
                    weight: .init { edge, _ in
                        costs.append(edge)
                        return 1
                    }
                )
            )
            graph.checkPass(rows: reached)
            let expected = family == .diamonds ? 1 << size : (family == .parallel ? size : 1)
            #expect(critical.pathCounts(from: 0)?[target] == expected)
            #expect(base.rows == Array(reached))
            let consumedOnce = base.sequences.allSatisfy(\.consumedOnce)
            #expect(consumedOnce)
            #expect(costs == reached.flatMap { base.adjacency[$0] })
        }

        @Test(arguments: families, [1, 8, 16])
        func sourceQueriesSkipUnreachableRows(_ family: GraphFamily, size: Int) {
            let (base, reached) = family.make(size: size)
            let graph = Ordered(base)
            let counts = graph.pathCounts(from: 0)
            #expect(counts?.count == base.adjacency.count)
            graph.checkPass(rows: reached)

            let other = Ordered(family.make(size: size).graph)
            var costs: [Int] = []
            let distances = other.checkedShortestDistances(
                from: 0,
                weight: .init { edge, _ in
                    costs.append(edge)
                    return -1
                }
            )
            #expect(distances?.count == reached.count)
            other.checkPass(rows: reached)
            #expect(costs == other.base.destinations)
        }
    #endif
}
