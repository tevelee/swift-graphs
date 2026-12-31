#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct MatchingOperationCountTests {
        private final class Participant: Hashable {
            var hashes = 0

            static func == (lhs: Participant, rhs: Participant) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private struct Offers: IncidenceGraph, BipartiteGraph {
            let workers = [Participant(), Participant()]
            let job = Participant()

            func leftPartition() -> [Participant] { workers }
            func rightPartition() -> [Participant] { [job] }
            func partition(of vertex: Participant) -> BipartitePartition? { vertex === job ? .right : .left }
            func outgoingEdges(of vertex: Participant) -> [Int] { vertex === workers[1] ? [0] : [] }
            func source(of edge: Int) -> Participant? { workers[1] }
            func destination(of edge: Int) -> Participant? { job }
        }

        @Test func forwardCandidatesUsePartitionPositionsWithoutHashingEachRow() {
            let offers = Offers()
            let partitions = MatchingPartitions(offers)
            for vertex in offers.workers + [offers.job] { vertex.hashes = 0 }
            var positions: [Int] = []
            offers.forEachMatchingCandidate(in: partitions) { index, target, edge, reversed in
                positions.append(index)
                #expect(target === offers.job)
                #expect(edge == 0)
                #expect(!reversed)
            }
            #expect(positions == [1])
            #expect(offers.workers.allSatisfy { $0.hashes == 0 })
            #expect(offers.job.hashes == 0)
        }

        private final class Jobs: IncidenceGraph, VertexListGraph, BipartiteGraph {
            let left = CountedSequence([0, 1, 4])
            let right = CountedSequence([2, 3, 5])
            let edges = [(0, 2), (0, 3), (2, 1)]
            var listings = 0
            var rows: [Int] = []

            func vertices() -> some Sequence<Int> {
                listings += 1
                return allVertices()
            }
            var vertexCount: Int { 6 }
            func leftPartition() -> CountedSequence<Int> { left }
            func rightPartition() -> CountedSequence<Int> { right }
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
                #expect(jobs.listings == 0)
                #expect(jobs.left.consumedOnce && jobs.right.consumedOnce)
                #expect(jobs.rows == [0, 1, 4, 2, 3, 5])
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
                #expect(jobs.listings == 0)
                #expect(jobs.left.consumedOnce && jobs.right.consumedOnce)
                #expect(jobs.rows == [0, 1, 4, 2, 3, 5])
            }
            check(.hopcroftKarp())
            check(.hungarian(maximizing: .uniform(1)))
        }
    }
#endif
