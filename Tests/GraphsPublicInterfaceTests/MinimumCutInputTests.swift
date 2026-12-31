#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct MinimumCutInputTests {
        private class UndirectedRows: UndirectedIncidenceGraph, VertexListGraph {
            // Two parallel links separate vertex 0 from a more tightly joined pair.
            let links = [(0, 1), (1, 0), (1, 2), (1, 2), (2, 1), (0, 0)]
            var rows: [Int] = []
            var listing = [0, 1, 2]
            var repeatableRows = false

            func vertices() -> [Int] { listing }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = !repeatableRows && rows.contains(v)
                rows.append(v)
                let row = (0 ..< 2 * links.count).filter { !repeated && source(of: $0) == v }
                return AnyIterator(row.makeIterator())
            }

            func outDegree(of v: Int) -> Int { (0 ..< 2 * links.count).filter { source(of: $0) == v }.count }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
            func source(of edge: Int) -> Int? { edge.isMultiple(of: 2) ? links[edge / 2].0 : links[edge / 2].1 }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        }

        private final class Input: UndirectedRows, EdgeListGraph {
            var listings = 0
            var edgeCount: Int { links.count }

            func edges() -> [Int] {
                listings += 1
                return listings == 1 ? [6, 2, 4, 10, 0, 8] : []
            }
        }

        private final class Roads: IncidenceGraph, VertexListGraph, EdgeValuedGraph {
            let links = [(0, 1, 8), (2, 1, 2), (0, 2, 1), (0, 0, 20)]
            let towns = AnyIterator([0, 1, 2, 0].makeIterator())
            var rows: [Int] = []
            var onRead: () -> Void = {}

            func vertices() -> AnyIterator<Int> { towns }
            var vertexCount: Int { 4 }
            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                rows.append(v)
                var row = links.indices.filter { links[$0].0 == v }.makeIterator()
                return AnyIterator {
                    self.onRead()
                    return row.next()
                }
            }
            func outDegree(of v: Int) -> Int { links.filter { $0.0 == v }.count }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? { links[edge].1 }
            subscript(edge: Int) -> Int { links[edge].2 }
        }

        /// A path of one-way links that lists its edges only once.
        private final class OneWayInput: IncidenceGraph, VertexListGraph, EdgeListGraph {
            let links = [(1, 0), (1, 2), (3, 2)]
            var listings = 0

            func vertices() -> Range<Int> { 0 ..< 4 }
            var vertexCount: Int { 4 }
            var edgeCount: Int { links.count }

            func edges() -> Range<Int> {
                listings += 1
                return listings == 1 ? 0 ..< links.count : 0 ..< 0
            }

            func outgoingEdges(of v: Int) -> [Int] { links.indices.filter { links[$0].0 == v } }
            func outDegree(of v: Int) -> Int { outgoingEdges(of: v).count }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? { links[edge].1 }
        }

        private struct Vertex: Hashable {
            let id: Int
            let onHash: () -> Void

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                onHash()
                hasher.combine(id)
            }
        }

        // Two distinct descriptors with the same endpoints force the cut to index both.
        private struct ParallelLinks: VertexListGraph, EdgeListGraph, IncidenceGraph {
            let start: Vertex
            let end: Vertex
            let links: [Vertex]

            func vertices() -> [Vertex] { [start, end] }
            var vertexCount: Int { 2 }
            func edges() -> [Vertex] { links }
            var edgeCount: Int { links.count }
            func outgoingEdges(of vertex: Vertex) -> [Vertex] { vertex == start ? links : [] }
            func source(of edge: Vertex) -> Vertex? { start }
            func destination(of edge: Vertex) -> Vertex? { end }
        }

        private static func checkCutHashes(stop: Int?) -> Int {
            var buildingResult = false
            var hashes = 0
            func key(_ id: Int) -> Vertex {
                Vertex(id: id) {
                    guard buildingResult else { return }
                    hashes += 1
                    if hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
            let input = ParallelLinks(start: key(0), end: key(1), links: [key(2), key(3)])
            try? input.withTaskCancellation { graph in
                let cut = graph.minimumCut(
                    using: .stoerWagner(weight: .uniform(1)).observing { event in
                        if case .verticesMerged = event { buildingResult = true }
                    }
                )
                if let stop {
                    #expect(cut == nil)
                    #expect(hashes == stop)
                } else {
                    #expect(cut?.cutEdges == input.links)
                }
            }
            return hashes
        }

        @Test func cancellationAtAnyResultHashDiscardsTheCut() async throws {
            let count = Self.checkCutHashes(stop: nil)
            try #require(count > 0)
            for stop in 1 ... count {
                await Task { _ = Self.checkCutHashes(stop: stop) }.value
            }
        }

        @Test func tiedPhaseUsesVertexOrderWithoutQuadraticHashing() {
            var hashes = 0
            let vertices = (0 ..< 96).reversed().map { id in Vertex(id: id) { hashes += 1 } }
            let graph = InlineGraph(vertices: vertices) { _ in [Vertex]() }
            var order: [Int] = []
            var phaseHashes = 0
            let result = graph.minimumCut(
                using: .stoerWagner(weight: .uniform(1)).observing { event in
                    switch event {
                        case .phaseStarted(0): hashes = 0
                        case .vertexAdded(let addition):
                            if order.count < vertices.count { order.append(addition.vertex.id) }
                        case .phaseCompleted(let completion):
                            if completion.phase == 0 { phaseHashes = hashes }
                        default: break
                    }
                }
            )
            #expect(result?.cutWeight == 0)
            #expect(order == vertices.map(\.id))
            // Allow several lookups per vertex, but none per pair of tied candidates.
            #expect(phaseHashes <= 8 * vertices.count)
        }

        @Test func cutsWithDifferentParallelEdgesCanHaveTheSameWeight() throws {
            func cut(_ pairs: [(Int, Int)]) throws -> MinimumCutResult<Int, SimpleEdge<Int>, Int> {
                let links = InlineGraph(vertices: 0 ... 1, edges: pairs)
                return try #require(links.minimumCut(weight: .uniform(1)))
            }
            let first = try cut([(0, 1), (0, 1), (1, 0)])
            let second = try cut([(0, 1), (1, 0), (1, 0)])
            #expect(first.partitionA == second.partitionA && first.partitionB == second.partitionB)
            #expect(first.cutWeight == 3 && second.cutWeight == 3)
            #expect(first != second)
        }

        @Test func negativeLinksCannotCertifyAMinimumCut() {
            // The cut {0, 3} | {1, 2} weighs 1 - 1 = 0. The lightest phase weighs 1.
            let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3], edges: [(0, 1, 1), (0, 2, -1), (0, 3, 1), (1, 2, 2)])
            var events = 0
            let result = graph.minimumCut(using: .stoerWagner().observing { _ in events += 1 })
            #expect(result == nil)
            #expect(events == 0)
            #expect(graph.undirected().minimumCut(weight: .value) == nil)
        }

        @Test func invalidWeightStopsBeforeTheNextLink() {
            let graph = UndirectedRows()
            var reads: [Int] = []
            let cut = graph.minimumCut(
                weight: .edge { edge in
                    reads.append(edge)
                    return -1
                }
            )
            #expect(cut == nil)
            #expect(graph.rows == [0])
            #expect(reads == [0])
        }

        @Test func loopsDoNotConnectTheSidesOfACut() {
            let graph = WeightedGraph<Int, Int>(edges: [(0, 0, -1), (0, 1, 0), (1, 1, -2)])
            #expect(graph.minimumCut(weight: .value)?.cutWeight == 0)
            #expect(graph.undirected().minimumCut(weight: .value)?.cutWeight == 0)
        }

        @Test func durationsAreCutWeights() throws {
            let links = WeightedGraph<String, Duration>(edges: [("api", "cache", .milliseconds(3)), ("cache", "store", .milliseconds(1))]).undirected()
            let cut = try #require(links.minimumCut(using: .stoerWagner()))
            #expect(cut.cutWeight == .milliseconds(1))
            #expect(try #require(links.minimumCut(weight: .value)).cutWeight == .milliseconds(1))
        }

        private final class SinglePassRoad: UndirectedIncidenceGraph, VertexListGraph {
            let listing = AnyIterator([0, 1].makeIterator())
            var rows: [Int] = []
            var vertexCount: Int { 2 }
            func vertices() -> AnyIterator<Int> { listing }
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                rows.append(vertex)
                return AnyIterator([vertex].makeIterator())
            }
            func outDegree(of vertex: Int) -> Int { 1 }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { 1 - edge }
            func edgeIdentity(of edge: Int) -> Int { 0 }
        }

        @Test func filteredSinglePassVerticesKeepACrossingFromTheLaterEndpoint() throws {
            let road = SinglePassRoad()
            let directed = road.filterEdges { $0 == 1 }
            let cut = try #require(directed.minimumCut(weight: .uniform(1)))
            #expect(cut.cutWeight == 1)
            #expect(cut.cutEdges == [1])
            #expect(!cut.isCutEdge(0))
            #expect(road.rows == [0, 1])
        }

        @Test func directedRowsSupplyEveryLinkOnce() throws {
            let graph = Roads()
            let cut = try #require(graph.minimumCut(using: .stoerWagner()))
            #expect(cut.cutWeight == 3)
            #expect(cut.cutEdges == [2, 1])
            #expect(graph.rows == [0, 1, 2])
            #expect(Roads().minimumCut(weight: .value) == cut)
        }

        @Test func cancellationWhileReadingARowDoesNotOpenAnother() async {
            await Task {
                let graph = Roads()
                var reads = 0
                graph.onRead = {
                    reads += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { $0.minimumCut(weight: .uniform(1)) }
                }
                #expect(reads == 1)
                #expect(graph.rows == [0])
            }.value
        }

        @Test func earlierRowSuppliesEveryParallelLinkUnlessAnEdgeListIsAvailable() throws {
            func cut<G: IncidenceGraph<Int, Int> & VertexListGraph>(_ graph: G) throws -> MinimumCutResult<Int, Int, Int> {
                try #require(graph.minimumCut(using: .stoerWagner(weight: .uniform(1))))
            }
            let rows = UndirectedRows()
            rows.listing = [1, 2, 0, 1]
            let result = try cut(rows)
            #expect(rows.rows == [1, 2, 0])
            #expect(result.cutWeight == 2)
            #expect(result.cutEdges == [1, 2])
            #expect((0 ..< 12).filter(result.isCutEdge) == [0, 1, 2, 3])

            let listed = Input()
            listed.listing = rows.listing
            let original = try cut(listed)
            #expect(original.cutEdges == [2, 0])
            #expect(listed.listings == 1)
            #expect(original == result)
        }

        @Test func bothIncidencesIdentifyEachCutLinkWithoutReopeningRows() throws {
            let graph = Input()
            let cut = try #require(graph.minimumCut(weight: .uniform(1)))
            #expect(cut.cutWeight == 2)
            #expect(cut.cutEdges == [2, 0])
            #expect((0 ..< 12).filter(cut.isCutEdge) == [0, 1, 2, 3])
            #expect(graph.listings == 1)
            #expect(graph.rows.sorted() == [0, 1, 2])
        }

        @Test(arguments: [false, true])
        func repeatedVerticesDoNotMultiplyParallelLinks(repeatableRows: Bool) throws {
            let graph = Input()
            graph.listing = [0, 1, 2, 0]
            graph.repeatableRows = repeatableRows
            let cut = try #require(graph.minimumCut(weight: .uniform(1)))
            #expect(cut.cutWeight == 2)
            #expect(cut.cutEdges == [2, 0])
            #expect(graph.rows == [0, 1, 2])
            #expect(graph.listings == 1)
        }

        @Test func oneWayLinksAreListedOnce() throws {
            let graph = OneWayInput()
            let costs = [5, 2, 4]
            let cut = try #require(graph.minimumCut(weight: .init { edge, _ in costs[edge] }))
            #expect(cut.cutWeight == 2)
            #expect(cut.cutEdges == [1])
            #expect([cut.partitionA, cut.partitionB].contains([0, 1]))
            #expect(graph.listings == 1)
        }

        @Test func cancellationInTheCostOfAOneWayLinkStopsTheSearch() async {
            // The search asks for all three costs first, and then again for the cut.
            for stop in 1 ... 4 {
                await Task {
                    var calls = 0
                    try? OneWayInput().withTaskCancellation { graph in
                        let result = graph.minimumCut(
                            weight: .init { _, _ in
                                calls += 1
                                if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                                return 1
                            }
                        )
                        #expect(result == nil)
                    }
                    #expect(calls == stop)
                }.value
            }
        }

        @Test func cancellationInTheCostStopsConstructionAndWitnessCollection() async {
            for duringListing in [false, true] {
                await Task {
                    let input = Input()
                    var stopped = false
                    try? input.withTaskCancellation { graph in
                        let result = graph.minimumCut(
                            weight: .init { _, _ in
                                #expect(!stopped)
                                if (input.listings > 0) == duringListing {
                                    stopped = true
                                    withUnsafeCurrentTask { $0?.cancel() }
                                }
                                return 1
                            }
                        )
                        #expect(result == nil)
                    }
                    #expect(stopped)
                    #expect(input.rows.count == (duringListing ? 3 : 1))
                }.value
            }
        }

        @Test func cancelledPhasesDoNotPublishPartialCuts() async {
            var events = 0
            let expected = Input().minimumCut(using: .stoerWagner(weight: .uniform(1)).observing { _ in events += 1 })
            #expect(expected?.cutWeight == 2)
            for stop in 0 ..< events {
                await Task {
                    var calls = 0
                    let input = Input()
                    try? input.withTaskCancellation { graph in
                        let result = graph.minimumCut(
                            using: .stoerWagner(weight: .uniform(1)).observing { _ in
                                calls += 1
                                if calls == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        )
                        #expect(result == nil)
                    }
                    #expect(calls == stop + 1)
                    #expect(input.listings == 0)
                }.value
            }
        }

        @Test func phasesDoNotHashVertices() throws {
            final class Hashes { var count = 0 }
            let hashes = Hashes()
            func vertex(_ id: Int) -> Vertex { Vertex(id: id) { hashes.count += 1 } }
            let count = 24
            // Vertex 0 has the weakest links in an otherwise complete graph.
            let links = (0 ..< count).flatMap { a in (a + 1 ..< count).map { (vertex(a), vertex($0)) } }
            let graph = InlineGraph(vertices: (0 ..< count).map(vertex), edges: links).indexingIncomingEdges().undirected()
            var started = 0
            var completed = 0
            hashes.count = 0
            let cut = try #require(
                graph.minimumCut(
                    using: .stoerWagner(weight: .uniform(1)).observing { event in
                        if case .phaseStarted(let phase) = event, phase == 0 { started = hashes.count }
                        if case .phaseCompleted = event { completed = hashes.count }
                    }
                )
            )
            #expect(cut.cutWeight == count - 1)
            #expect(completed == started)
        }
    }
#endif
