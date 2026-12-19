import Graphs
import Testing

struct SinglePassTreeTests {
    private final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        let arcs: [(Int, Int)]
        let counting: Bool
        var listings = 0
        var scans = 0
        var rows: [Int] = []
        var reverseRows: [Int] = []

        let size: Int

        init(_ arcs: [(Int, Int)], counting: Bool, size: Int = 3) {
            self.size = size
            self.arcs = arcs
            self.counting = counting
        }

        var vertexCount: Int { counting ? Array(vertices()).count : size }
        var edgeCount: Int { counting ? Array(edges()).count : arcs.count }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((listings == 1 ? Array(0 ..< size) : []).makeIterator())
        }

        func edges() -> AnyIterator<Int> {
            scans += 1
            return AnyIterator((scans == 1 ? Array(arcs.indices) : []).makeIterator())
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = rows.contains(vertex)
            rows.append(vertex)
            return AnyIterator(arcs.indices.filter { !repeated && arcs[$0].0 == vertex }.makeIterator())
        }

        func incomingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = reverseRows.contains(vertex)
            reverseRows.append(vertex)
            return AnyIterator(arcs.indices.filter { !repeated && arcs[$0].1 == vertex }.makeIterator())
        }

        func inDegree(of vertex: Int) -> Int { arcs.filter { $0.1 == vertex }.count }
        func outDegree(of vertex: Int) -> Int { arcs.filter { $0.0 == vertex }.count }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }
    }

    enum Strategy: CaseIterable {
        case standard, dfs, bfs, singlePass

        fileprivate func check<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
            switch self {
                case .standard: graph.isTree()
                case .dfs: graph.isTree(using: .dfs())
                case .bfs: graph.isTree(using: .bfs())
                case .singlePass: graph.isTree(using: .singlePass())
            }
        }
    }

    @Test(arguments: Strategy.allCases, [false, true])
    func rootCanComeLast(strategy: Strategy, counting: Bool) {
        let graph = Input([(2, 0), (2, 1)], counting: counting)
        #expect(strategy.check(graph))
        #expect(graph.listings == 1)
        #expect(graph.scans == 1)
        #expect(graph.rows == [2, 0, 1])
    }

    @Test(arguments: Strategy.allCases)
    func followsTheSelectedSearchOrder(strategy: Strategy) {
        let graph = Input([(3, 0), (3, 1), (0, 2)], counting: false, size: 4)
        #expect(strategy.check(graph))
        #expect(graph.rows == (strategy == .bfs ? [3, 0, 1, 2] : [3, 0, 2, 1]))
    }

    @Test(arguments: Strategy.allCases)
    func isolatedRootCannotHideADisjointCycle(strategy: Strategy) {
        let graph = Input([(0, 1), (1, 0)], counting: false)
        #expect(!strategy.check(graph))
        #expect(graph.listings == 1)
        #expect(graph.rows == [2])
    }

    // A repeatable array can still come from a provider that can be called only once.
    private struct ArrayInput: IncidenceGraph, VertexListGraph, EdgeListGraph {
        let base: Input
        func vertices() -> [Int] { Array(base.vertices()) }
        func edges() -> [Int] { Array(base.edges()) }
        func outgoingEdges(of vertex: Int) -> [Int] { Array(base.outgoingEdges(of: vertex)) }
        func source(of edge: Int) -> Int? { base.source(of: edge) }
        func destination(of edge: Int) -> Int? { base.destination(of: edge) }
    }

    @Test(arguments: Strategy.allCases)
    func defaultCollectionCountsDoNotReopenTheProvider(strategy: Strategy) {
        let input = Input([(2, 0), (2, 1)], counting: false)
        #expect(strategy.check(ArrayInput(base: input)))
        #expect(input.listings == 1)
        #expect(input.scans == 1)
    }

    @Test(arguments: Strategy.allCases)
    func undirectedTreeDoesNotNeedAnOutwardOrientation(strategy: Strategy) {
        let input = Input([(0, 1), (2, 1)], counting: true)
        #expect(strategy.check(input.undirected()))
        #expect(input.listings == 1)
        #expect(input.scans == 1)
        #expect(input.rows == [0, 1, 2])
        #expect(input.reverseRows.sorted() == [0, 1, 2])
    }

    @Test func observedMismatchCountsAllEdgesWithoutOpeningRows() {
        let input = Input([(0, 1), (1, 2), (2, 0), (0, 0)], counting: true)
        var counts: [Int] = []
        let strategy = CompositeTreePropertyAlgorithm<Input>.dfs().observing { event in
            switch event {
                case .edgeCountChecked(let check): counts.append(check.expected)
                case .edgeCountMismatchDetected(let check): counts.append(check.actual)
                default: Issue.record("A size mismatch must stop the check")
            }
        }
        #expect(!input.isTree(using: strategy))
        #expect(counts == [2, 4])
        #expect(input.scans == 1)
        #expect(input.rows.isEmpty)
    }

    private final class Checks: ConnectedPropertyAlgorithm, CyclicPropertyAlgorithm {
        typealias Graph = AdjacencyList
        typealias Event = Never
        var connected = true
        var calls: [String] = []

        func isConnected(in graph: Graph, observation: AlgorithmObservation<Event>?) -> Bool {
            calls.append("connected")
            return connected
        }

        func isCyclic(in graph: Graph, observation: AlgorithmObservation<Event>?) -> Bool {
            calls.append("cyclic")
            return true
        }
    }

    @Test func explicitStrategiesOwnTheirDecisionsAndShortCircuit() {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let child = graph.addVertex()
        graph.addEdge(from: root, to: child)
        let checks = Checks()
        let strategy = CompositeTreePropertyAlgorithm<AdjacencyList>.composite(connectedAlgorithm: checks, cyclicAlgorithm: checks)
        #expect(!graph.isTree(using: strategy))
        #expect(checks.calls == ["connected", "cyclic"])
        checks.calls = []
        checks.connected = false
        #expect(!graph.isTree(using: strategy))
        #expect(checks.calls == ["connected"])
    }

    @Test func compositeEventsStopAtCancellation() async {
        let expected = ["count", "connectivity", "connected", "acyclicity", "acyclic"]
        for stop in 0 ... expected.count {
            await Task {
                let input = Input([(2, 0), (2, 1)], counting: false)
                var events: [String] = []
                let result = try? input.withTaskCancellation { graph in
                    let strategy = CompositeTreePropertyAlgorithm<CancellableGraphView<Input>>.bfs().observing { event in
                        switch event {
                            case .edgeCountChecked: events.append("count")
                            case .edgeCountMismatchDetected: events.append("mismatch")
                            case .connectivityCheckStarted: events.append("connectivity")
                            case .connectivityDetermined(let connected): events.append(connected ? "connected" : "disconnected")
                            case .acyclicityCheckStarted: events.append("acyclicity")
                            case .acyclicityDetermined(let acyclic): events.append(acyclic ? "acyclic" : "cyclic")
                        }
                        if events.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    let answer = graph.isTree(using: strategy)
                    #expect(answer == (stop == 0))
                    return answer
                }
                #expect(result == (stop == 0 ? true : nil))
                #expect(events == Array(expected.prefix(stop == 0 ? expected.count : stop)))
                if stop == 1 || stop == 2 { #expect(input.rows.isEmpty) }
            }.value
        }
    }
}

extension SinglePassTreeTests {
    @Test(arguments: Strategy.allCases)
    func inducedTreeSharesRowsWithTheEdgeCount(strategy: Strategy) {
        let input = Input([(2, 0), (2, 3), (2, 1), (3, 0)], counting: true, size: 4)
        #expect(strategy.check(input.induced(by: [0, 1, 2])))
        #expect(input.rows.sorted() == [0, 1, 2])
        #expect(input.scans == 0)
    }

    @Test(arguments: Strategy.allCases)
    func inducedLinksKeepBothDirections(strategy: Strategy) {
        let input = Input([(0, 1), (2, 1)], counting: true)
        #expect(strategy.check(input.undirected().induced(by: [0, 1, 2])))
        #expect(input.rows.sorted() == [0, 1, 2])
        #expect(input.reverseRows.sorted() == [0, 1, 2])
    }

    @Test func traversalUsesTheSelectedOrderAfterCounting() {
        let input = Input([(2, 0), (2, 1)], counting: true)
        let graph = input.induced(by: [0, 1, 2]).orderingOutgoingEdges(by: >)
        var vertices: [Int] = []
        var edges: [Int] = []

        func check<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(_ source: G) -> Bool
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let strategy = DFSTreePropertyAlgorithm<G>.singlePass().observing { event in
                switch event {
                    case .vertexDiscovered(let vertex): vertices.append(vertex)
                    case .edgeExamined(let edge): edges.append(edge)
                    default: break
                }
            }
            return source.isTree(using: strategy)
        }
        #expect(check(graph))
        #expect(vertices == [2, 1, 0])
        #expect(edges == [1, 0])
        #expect(input.rows == [0, 1, 2])
    }

    private final class Links: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>
        var listings = 0
        var rows: [Int] = []

        var vertexCount: Int { 3 }
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((0 ..< (listings == 1 ? 3 : 0)).makeIterator())
        }

        func edges() -> [EdgeDescriptor] { [.init(source: 0, destination: 1), .init(source: 1, destination: 2)] }
        func edgeIdentity(of edge: EdgeDescriptor) -> Int { min(edge.source, edge.destination) }
        func source(of edge: EdgeDescriptor) -> Int? { edge.source }
        func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
            defer { rows.append(vertex) }
            guard !rows.contains(vertex) else { return [] }
            return (0 ..< 3).filter { abs($0 - vertex) == 1 }.map { .init(source: vertex, destination: $0) }
        }
    }

    @Test(arguments: Strategy.allCases, [false, true])
    func filteredTreeSharesTheSymmetryScan(strategy: Strategy, split: Bool) {
        let input = Links()
        let selected = input.filterEdges { !split || $0.source > $0.destination }
        #expect(strategy.check(selected))
        #expect(input.listings == 1)
        #expect(input.rows.sorted() == [0, 1, 2])
    }
}

extension SinglePassTreeTests {
    @Test(arguments: Strategy.allCases)
    func interruptedEdgeCountStopsBeforeTheNextSelectedRow(strategy: Strategy) async {
        await Task {
            let input = Input([(0, 1), (1, 2)], counting: true)
            let selection = input.induced(by: [0, 1, 2]).filterEdges { _ in
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            let answer = try? selection.withTaskCancellation { graph in
                let result = strategy.check(graph)
                #expect(!result)
                return result
            }
            #expect(answer == nil)
            #expect(input.rows == [0])
        }.value
    }
}

extension SinglePassTreeTests {
    @Test(arguments: Strategy.allCases)
    func reversedSelectionSharesBothDirections(strategy: Strategy) {
        let input = Input([(0, 1), (2, 1)], counting: true)
        let reversed = input.undirected().induced(by: [0, 1, 2]).reversed()
        #expect(strategy.check(reversed))
        #expect(input.rows.sorted() == [0, 1, 2])
        #expect(input.reverseRows.sorted() == [0, 1, 2])
    }

    @Test(arguments: [false, true])
    func reversalSwapsTraversalButPreservesTheListing(listFirst: Bool) {
        let input = Input([(0, 2), (0, 1), (3, 0)], counting: true, size: 4)
        let selected = input.undirected().induced(by: [0, 1, 2, 3])
        var comparisons = 0
        let reversed = selected.orderingOutgoingEdges {
            comparisons += 1
            return $0.base > $1.base
        }.reversed().memoized()
        if listFirst {
            #expect(reversed.edges().map(\.base) == [0, 1, 2])
            #expect(comparisons == 0)
        }
        let outgoing = reversed.outgoingEdges(of: 0)
        #expect(outgoing.map(\.base) == [0, 1, 2])
        #expect(outgoing.map(\.flipped) == [true, true, false])
        let incoming = reversed.incomingEdges(of: 0)
        #expect(incoming.map(\.base) == [2, 1, 0])
        #expect(incoming.map(\.flipped) == [true, false, false])
        #expect(reversed.edges().map(\.base) == [0, 1, 2])
        #expect(reversed.edges().map(\.flipped) == [false, false, true])
        #expect(reversed.edgeCount == 3)
        #expect(input.rows.sorted() == [0, 1, 2, 3])
        #expect(input.reverseRows.sorted() == [0, 1, 2, 3])
    }
}
