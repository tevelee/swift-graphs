#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct MatchingOperationCountTests {
        private final class Jobs: IncidenceGraph, VertexListGraph, BipartiteGraph {
            let listing = CountedSequence([0, 1, 2, 3, 4, 5])
            let edges = [(0, 2), (0, 3), (2, 1)]
            var leftReads = 0
            var rightReads = 0
            var rows: [Int] = []

            func vertices() -> CountedSequence<Int> { listing }
            var vertexCount: Int { listing.elements.count }
            func leftPartition() -> [Int] {
                leftReads += 1
                return [0, 1, 4]
            }
            func rightPartition() -> [Int] {
                rightReads += 1
                return [2, 3, 5]
            }
            func partition(of v: Int) -> BipartitePartition? {
                guard (0 ..< 6).contains(v) else { return nil }
                return [0, 1, 4].contains(v) ? .left : .right
            }
            func outgoingEdges(of v: Int) -> [Int] {
                rows.append(v)
                return edges.indices.filter { edges[$0].0 == v }
            }
            func source(of edge: Int) -> Int? { edges[edge].0 }
            func destination(of edge: Int) -> Int? { edges[edge].1 }
        }

        @Test func bothSolversRetainThePartitionsAndOriginalDescriptors() {
            func check(_ algorithm: some MatchingAlgorithm<Jobs>) {
                let jobs = Jobs()
                let result = jobs.maximumMatching(using: algorithm)
                #expect(result.matchingSize == 2)
                #expect(Set(result.matchingEdges) == [1, 2])
                #expect(result.unmatchedLeftVertices == [4])
                #expect(result.unmatchedRightVertices == [5])
                #expect(jobs.listing.consumedOnce)
                #expect(jobs.rows == jobs.listing.elements)
                #expect(jobs.leftReads == 1 && jobs.rightReads == 1)
            }
            check(.hopcroftKarp())
            check(.hungarian(minimizing: .uniform(1)))
        }

        @Test func hopcroftKarpReusesItsMatchedEdgesToFindFreeLeftVertices() {
            let jobs = Jobs()
            var partners = CountedMap<Int?>(nil)
            let count = jobs.maximumMatching(storingPartnersIn: &partners)
            #expect(count == 2)
            // The partner map resolves which left vertex owns each occupied right vertex.
            #expect(!partners.reads.isEmpty)
            #expect(partners.reads.allSatisfy { jobs.partition(of: $0) == .right })
        }

        @Test(arguments: [1, 32])
        func freeFirstChoicesNeedAtMostOnePartnerReadPerRoot(size: Int) throws {
            // Every row starts with a different free job, followed by all other jobs.
            let graph = InlineGraph(vertices: 0 ..< (2 * size)) { worker -> [Int] in
                guard worker < size else { return [] }
                return (0 ..< size).map { size + (worker + $0) % size }
            }
            let jobs = try #require(graph.bipartiteView(partition: { $0 < size ? .left : .right }))
            var partners = CountedMap<Int?>(nil)
            let count = jobs.maximumMatching(storingPartnersIn: &partners)
            #expect(count == size)
            #expect(partners.reads.count <= size)

            var visited: [Int] = []
            var examined: [SimpleEdge<Int>] = []
            var phases: [Int] = []
            var observed = CountedMap<Int?>(nil)
            let observedCount = jobs.maximumMatching(
                storingPartnersIn: &observed,
                using: .hopcroftKarp().observing { event in
                    switch event {
                        case .iterationStarted(let phase): phases.append(phase)
                        case .vertexExamined(let vertex): visited.append(vertex)
                        case .edgeExamined(let edge): examined.append(edge)
                        default: break
                    }
                }
            )
            #expect(observedCount == size)
            #expect(observed.reads.count <= size)
            #expect(observed.values == partners.values)
            #expect(phases == [1, 2])
            #expect(visited == Array(0 ..< size))
            #expect(examined == (0 ..< size).flatMap { graph.outgoingEdges(of: $0) })
        }

        @Test func outputClearsIsolatesAndWritesBothDirectionsWithoutRelisting() {
            func check(_ algorithm: some MatchingAlgorithm<Jobs>) {
                let jobs = Jobs()
                var partners = IndexedPropertyMap(count: 7, repeating: Int?.some(99))
                let count = jobs.maximumMatching(storingPartnersIn: &partners, using: algorithm)
                #expect(count == 2)
                #expect((0 ..< 7).map { partners[$0] } == [3, 2, 1, 0, nil, nil, 99])
                #expect(jobs.listing.consumedOnce)
                #expect(jobs.leftReads == 1 && jobs.rightReads <= 1)
            }
            check(.hopcroftKarp())
            check(.hungarian(maximizing: .uniform(1)))
        }
    }
#endif
