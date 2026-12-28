#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct SinglePassCondensationTests {
        private final class Input: BidirectionalGraph, VertexListGraph {
            // DFS enters 2 before 1. Original row order must still put 1's link first.
            let links: [(Int, Int)]

            init(_ links: [(Int, Int)] = [(0, 2), (2, 1), (1, 0), (2, 3), (1, 3), (2, 3), (3, 3)]) {
                self.links = links
            }

            let vertexCount = 5
            var listings = 0
            var destinations: [Int] = []
            var opened: [Int] = []
            var reversedRows: [Int] = []

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = opened.contains(v)
                opened.append(v)
                return AnyIterator(links.indices.filter { !repeated && links[$0].0 == v }.makeIterator())
            }

            func incomingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = reversedRows.contains(v)
                reversedRows.append(v)
                return AnyIterator(links.indices.filter { !repeated && links[$0].1 == v }.makeIterator())
            }

            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return links[edge].1
            }
            func outDegree(of v: Int) -> Int { links.filter { $0.0 == v }.count }
            func inDegree(of v: Int) -> Int { links.filter { $0.1 == v }.count }
        }

        private func check(_ graph: Input, _ result: KeyedGraph<Int, [Int], [Int]>, groups: [[Int]], reversed: Bool) throws {
            #expect(graph.listings == 1)
            #expect(graph.opened.sorted() == Array(0 ..< 5))
            #expect(graph.reversedRows.sorted() == (reversed ? Array(0 ..< 5) : []))
            #expect(result.vertices().compactMap { result[$0] } == groups)
            #expect(result.edgeCount == 1)
            let edge = try #require(result.edges().first)
            #expect(result[edge] == [4, 3, 5])
            #expect(Set(result[edge.source] ?? []) == [0, 1, 2])
            #expect(result[edge.destination] == [3])
        }

        @Test func allDirectedTriplesPreserveBothPartitionsAndOriginalIDs() {
            for mask in 0 ..< 512 {
                let links = (0 ..< 9).compactMap { mask & (1 << $0) == 0 ? nil : ($0 / 3, $0 % 3) }
                for reversed in [false, true] {
                    let graph = Input(links)
                    let result = reversed ? graph.condensation(using: .kosaraju()) : graph.condensation(using: .tarjan())
                    let groups = result.vertices().compactMap { result[$0] }
                    let reference =
                        reversed
                        ? Input(links).stronglyConnectedComponents(using: .kosaraju())
                        : Input(links).stronglyConnectedComponents(using: .tarjan())
                    var expected: [[Int]: [Int]] = [:]
                    for (id, link) in links.enumerated() {
                        let u = reference.vertexToComponent[link.0]!
                        let v = reference.vertexToComponent[link.1]!
                        if u != v { expected[[u, v], default: []].append(id) }
                    }
                    guard groups == reference.components, result.edgeCount == expected.count,
                        result.edges().allSatisfy({ expected.removeValue(forKey: [$0.source, $0.destination]) == result[$0] }),
                        expected.isEmpty, graph.listings == 1, graph.opened.sorted() == Array(0 ..< 5)
                    else {
                        Issue.record("Incorrect condensation for mask \(mask), Kosaraju \(reversed)")
                        return
                    }
                }
            }
        }

        private struct FixedGroups: StronglyConnectedComponentsAlgorithm {
            typealias Graph = Input
            typealias Event = Never
            func stronglyConnectedComponents(in graph: Input, observation: AlgorithmObservation<Never>?) -> StronglyConnectedComponentsResult<Int> {
                .init(components: [[4], [3], [0, 1, 2]])
            }
        }

        @Test func clientStrategyKeepsItsOwnKeysAndConcreteGraph() throws {
            let graph = Input()
            let groups = [[4], [3], [0, 1, 2]]
            try check(graph, graph.condensation(using: FixedGroups()), groups: groups, reversed: false)
        }

        @Test(arguments: [[], [[], []], [[0, 1, 2, 3, 4]], [[], [0, 1], []]])
        func quotientPreservesSinglePassInputWithoutPossibleCrossings(groups: [[Int]]) {
            let graph = Input()
            let result = graph.quotient(by: VertexPartition(groups: groups))
            #expect(result.vertices().compactMap { result[$0] } == groups)
            #expect(result.edgeCount == 0)
            #expect(graph.listings == 0)
            #expect(graph.opened.isEmpty)
            #expect(graph.destinations.isEmpty)
        }

        @Test func tarjanSkipsRegroupingWhenEveryEdgeIsInternal() {
            let graph = Input([(0, 1), (1, 2), (2, 3), (3, 4), (4, 0), (3, 1), (4, 4)])
            let result = graph.condensation()
            #expect(result.vertexCount == 1)
            #expect(result.edgeCount == 0)
            #expect(graph.destinations.sorted() == Array(graph.links.indices))
        }

        @Test func defaultKeepsCrossingsInIncidenceOrder() throws {
            let graph = Input()
            let groups = Input().stronglyConnectedComponents(using: .tarjan()).components
            try check(graph, graph.condensation(), groups: groups, reversed: false)
        }

        @Test func tarjanKeepsEventsAndParallelEdges() throws {
            let graph = Input()
            var events: [String] = []
            let algorithm = TarjanStronglyConnectedComponents<Input>().observing { events.append(String(describing: $0)) }
            let groups = Input().stronglyConnectedComponents(using: algorithm).components
            let expected = events
            events.removeAll()
            let result = graph.condensation(using: algorithm)
            #expect(events == expected)
            try check(graph, result, groups: groups, reversed: false)
        }

        @Test func bothPassesShareUndirectedInputs() {
            let input = Input([(0, 1), (1, 2)])
            let groups = input.undirected().stronglyConnectedComponents().components
            #expect(groups == [[4], [3], [0, 1, 2]])
            #expect(input.listings == 1)
            #expect(input.opened.sorted() == Array(0 ..< 5))
            #expect(input.reversedRows.sorted() == Array(0 ..< 5))
        }

        @Test func splitDirectionsKeepTheOriginalComponentsAndCrossingEdges() throws {
            // The forward projection is the original directed graph. A transpose must
            // recover the incoming rows even though the view already read both directions.
            let expected = Input().stronglyConnectedComponents(using: .kosaraju()).components
            let input = Input()
            let view = input.undirected().filterEdges { !$0.flipped }
            var completed: [[Int]] = []
            var examined: [Int] = []
            let result = view.condensation(
                using: .kosaraju().observing { event in
                    switch event {
                        case .componentFinished(let group): completed.append(group)
                        case .edgeExamined(let edge): examined.append(edge.base)
                        default: break
                    }
                }
            )
            #expect(completed == expected)
            #expect(result.vertices().compactMap { result[$0] } == expected)
            #expect(result.edgeCount == 1)
            let crossing = try #require(result.edges().first)
            #expect(result[crossing].map(\.base) == [4, 3, 5])
            #expect(examined.sorted() == (Array(input.links.indices) + Array(input.links.indices)).sorted())
            #expect(input.listings == 1)
            #expect(input.opened.sorted() == Array(0 ..< 5))
            #expect(input.reversedRows.sorted() == Array(0 ..< 5))
        }

        private struct Outgoing: IncidenceGraph, VertexListGraph {
            let input: Input
            var vertexCount: Int { input.vertexCount }
            func vertices() -> AnyIterator<Int> { input.vertices() }
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { input.outgoingEdges(of: vertex) }
            func outDegree(of vertex: Int) -> Int { input.outDegree(of: vertex) }
            func source(of edge: Int) -> Int? { input.source(of: edge) }
            func destination(of edge: Int) -> Int? { input.destination(of: edge) }
        }

        @Test func kosarajuBuildsMissingRowsDuringTheFirstPass() throws {
            let input = Input()
            var events: [String] = []
            let algorithm = Kosaraju<Outgoing>().observing { events.append(String(describing: $0)) }
            let groups = Outgoing(input: input).stronglyConnectedComponents(using: algorithm).components
            #expect(groups == [[4], [0, 1, 2], [3]])
            #expect(input.listings == 1)
            #expect(input.opened.sorted() == Array(0 ..< 5))
            #expect(input.destinations.sorted() == Array(input.links.indices))
            let expected = events
            events.removeAll()
            let other = Input()
            let result = Outgoing(input: other).condensation(using: algorithm)
            #expect(events == expected)
            try check(other, result, groups: groups, reversed: false)
        }

        @Test func kosarajuKeepsNativeIncomingOrderEvenThroughAGenericQuery() {
            func groups<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> [[Int]] where G.VertexDescriptor == Int {
                graph.stronglyConnectedComponents(using: .kosaraju()).components
            }
            // The input lists 2 → 0 before 1 → 0. Forward DFS encounters 1 → 0 first.
            let links = [(0, 1), (0, 2), (2, 0), (1, 0)]
            let native = Input(links)
            #expect(groups(native) == [[4], [3], [0, 2, 1]])
            #expect(native.reversedRows.sorted() == Array(0 ..< 5))
            #expect(groups(Outgoing(input: Input(links))) == [[4], [3], [0, 1, 2]])
        }

        @Test func outgoingGraphsKeepTarjanAsTheDefault() {
            let links = [(0, 1), (1, 2), (2, 3), (3, 4)]
            let forward = Outgoing(input: Input(links)).stronglyConnectedComponents(using: .kosaraju())
            let backward = Outgoing(input: Input(links)).stronglyConnectedComponents()
            #expect(forward.components == [[0], [1], [2], [3], [4]])
            #expect(backward.components == [[4], [3], [2], [1], [0]])
        }

        @Test func kosarajuKeepsBothPassesAndParallelEdges() throws {
            let graph = Input()
            var events: [String] = []
            let algorithm = Kosaraju<Input>().observing { events.append(String(describing: $0)) }
            let groups = Input().stronglyConnectedComponents(using: algorithm).components
            let expected = events
            events.removeAll()
            let result = graph.condensation(using: algorithm)
            #expect(events == expected)
            try check(graph, result, groups: groups, reversed: true)
        }
    }
#endif
