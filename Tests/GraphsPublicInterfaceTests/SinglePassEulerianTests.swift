import Graphs
import Testing

struct SinglePassEulerianTests {
    final class Input: BidirectionalGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let arcs: [(Int, Int)]
        var listing = [3, 1, 0, 2]
        var listings = 0
        var listed: [Int] = []
        var outgoing: [Int] = []
        var incoming: [Int] = []
        var onRead: ((Int) -> Void)?

        init(_ arcs: [(Int, Int)]) { self.arcs = arcs }
        func vertices() -> some Collection<Int> {
            listings += 1
            return (listings == 1 ? listing : []).lazy.map { vertex in
                self.listed.append(vertex)
                return vertex
            }
        }
        func outgoingEdges(of vertex: Int) -> [Int] {
            defer { outgoing.append(vertex) }
            return outgoing.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
        }
        func incomingEdges(of vertex: Int) -> [Int] {
            defer { incoming.append(vertex) }
            return incoming.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].1 == vertex }
        }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? {
            onRead?(edge)
            return arcs[edge].1
        }
    }

    static var trail: Input { Input([(0, 1), (0, 1), (1, 0), (1, 2), (2, 2)]) }
    static var circuit: Input { Input([(0, 1), (1, 2), (2, 0), (2, 2)]) }

    @Test func selectingTheEulerianQueriesLeavesSinglePassRowsUntouched() {
        let input = Self.trail
        let queries = input.eulerian
        #expect(input.listings == 0 && input.outgoing.isEmpty && input.incoming.isEmpty)
        #expect(queries.hasPath())
        #expect(input.listings == 1)
    }

    @Test func savedQueriesKeepTheOriginalValueGraph() {
        var graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1)])
        let open = graph.eulerian
        graph.addEdge(from: 1, to: 0, value: 1)
        #expect(open.hasPath(using: .bfs()) && !open.hasCycle())
        #expect(graph.eulerian.hasCycle(using: .dfs()))
        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            #expect(open.path()?.vertices == [0, 1] && open.cycle() == nil)
            #expect(graph.eulerian.cycle(using: .hierholzer())?.edges.count == 2)
        #endif
    }

    private final class Stop: Hashable {
        var cancelOnHash = false
        var lateHashes = 0

        static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            if cancelOnHash { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private struct Circuit: BidirectionalGraph, VertexListGraph {
        let stops = [Stop(), Stop(), Stop()]
        func vertices() -> [Stop] { stops }
        func outgoingEdges(of vertex: Stop) -> [Int] { [stops.firstIndex(of: vertex)!] }
        func incomingEdges(of vertex: Stop) -> [Int] { [(stops.firstIndex(of: vertex)! + 2) % 3] }
        func source(of edge: Int) -> Stop? { stops[edge] }
        func destination(of edge: Int) -> Stop? { stops[(edge + 1) % 3] }
    }

    @Test(arguments: 1 ... 3)
    func interruptedBreadthFirstCheckDoesNotHashTheVisitedPrefix(limit: Int) async {
        await Task {
            let input = Circuit()
            var finished = 0
            let result = try? input.withTaskCancellation { graph in
                typealias View = CancellableGraphView<Circuit>
                let strategy = TraversalBasedConnectedProperty<View, BreadthFirstSearch<View>>.bfs().observing { event in
                    if case .vertexFinished = event {
                        finished += 1
                        if finished == limit { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                let connected = graph.eulerian.hasCycle(using: strategy)
                #expect(!connected)
                return connected
            }
            #expect(result == nil)
            #expect(finished == limit)
            #expect(input.stops.map(\.lateHashes) == [0, 0, 0])
        }.value
    }

    @Test(arguments: [false, true])
    func depthFirstMembershipAfterTheLastFinish(custom: Bool) async throws {
        try await Task {
            let input = Circuit()
            var finishes = 0
            let graph = try input.withTaskCancellation { $0 }
            typealias View = CancellableGraphView<Circuit>
            typealias Check = TraversalBasedConnectedProperty<View, OrderedDepthFirstSearch<View>>
            let check: Check = custom ? .init(using: .dfs(order: .postorder), startingVertex: { _ in nil }) : .dfs()
            let observed = check.observing { event in
                if case .vertexFinished = event {
                    finishes += 1
                    if finishes == input.stops.count {
                        for stop in input.stops { stop.cancelOnHash = true }
                    }
                }
            }
            let connected = graph.eulerian.hasCycle(using: observed)
            #expect(finishes == 3)
            #expect(connected == !custom)
            #expect(Task.isCancelled == custom)
            #expect(input.stops.map(\.lateHashes) == [0, 0, 0])
        }.value
    }

    @Test func depthFirstCheckDoesNotCountSeparateCyclesTogether() {
        let input = Input([(0, 1), (1, 0), (2, 2)])
        #expect(!input.eulerian.hasCycle(using: .dfs()))
        #expect(input.listings == 1)
        #expect(input.outgoing == [3, 1, 0, 2])
    }

    @Test func aDegreeMismatchSkipsTheRestOfTheListing() {
        let input = Input([(3, 0), (3, 2)])
        #expect(!input.eulerian.hasPath())
        #expect(input.listed == [3])
        #expect(input.outgoing == [3])
    }

    @Test func repeatedVerticesDoNotReopenSinglePassRows() {
        let graph = Self.trail
        graph.listing = [3, 1, 1, 0, 2, 0, 3]
        #expect(graph.eulerian.hasPath())
        #expect(graph.outgoing == [3, 1, 0, 2])
        #expect(graph.incoming == graph.outgoing)
    }

    private struct RepeatedListing: BidirectionalGraph, VertexListGraph {
        let closed: Bool
        func vertices() -> [Int] { [2, 0, 2, 1, 0] }
        func outgoingEdges(of vertex: Int) -> [Int] { closed || vertex != 2 ? [vertex] : [] }
        func incomingEdges(of vertex: Int) -> [Int] { closed || vertex != 0 ? [(vertex + 2) % 3] : [] }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { (edge + 1) % 3 }
    }

    @Test func repeatedVerticesDoNotChangeEulerianEndpointsOrEdgeCounts() {
        let cycle = RepeatedListing(closed: true)
        let path = RepeatedListing(closed: false)
        #expect(cycle.eulerian.hasCycle())
        #expect(cycle.eulerian.hasCycle(using: .dfs()))
        #expect(path.eulerian.hasPath())
        #expect(path.eulerian.hasPath(using: .bfs()))
        #expect(!path.eulerian.hasCycle())
        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            #expect(cycle.eulerian.cycle()?.vertices == [2, 0, 1, 2])
            #expect(path.eulerian.path()?.vertices == [0, 1, 2])
        #endif
    }

    @Test func eligibilityAndTraversalShareIncidences() {
        #expect(Self.trail.eulerian.hasPath())
        #expect(!Self.trail.eulerian.hasCycle())
        #expect(Self.circuit.eulerian.hasCycle())
        #expect(Self.trail.eulerian.hasPath(using: .bfs()))
        #expect(Self.circuit.eulerian.hasCycle(using: .dfs()))
        #expect(!Input([(0, 0), (1, 1)]).eulerian.hasCycle())
        #expect(Self.circuit.undirected().eulerian.hasCycle())
        #expect(Self.circuit.undirected().eulerian.hasCycle(using: .dfs()))
        #expect(Self.trail.undirected().eulerian.hasPath(using: .bfs()))
    }

    @Test func connectivityObserversSeeOriginalDescriptors() {
        var discovered: [Int] = []
        var examined: [Int] = []
        let strategy = TraversalBasedConnectedProperty<Input, BreadthFirstSearch<Input>>.bfs().observing { event in
            if case .vertexDiscovered(let vertex) = event { discovered.append(vertex) }
            if case .edgeExamined(let edge) = event { examined.append(edge) }
        }
        let graph = Self.trail
        #expect(graph.eulerian.hasPath(using: strategy))
        #expect(discovered == [0, 1, 2])
        #expect(examined == [0, 1, 2, 3, 4])
        #expect(graph.listings == 1)
        #expect(graph.outgoing == [3, 1, 0, 2])
    }

    @Test func repeatedDepthFirstEmissionsDoNotStandInForDistinctVertices() {
        let order = DepthFirstOrder<Input> { _, emit in
            .init { event in
                if case .vertexDiscovered = event { emit(0) }
            }
        }
        let strategy = TraversalBasedConnectedProperty<Input, OrderedDepthFirstSearch<Input>>(
            using: .dfs(order: order),
            startingVertex: { _ in nil }
        )
        #expect(!Self.trail.eulerian.hasPath(using: strategy))
    }

    @Test func depthFirstObserversKeepOriginalVerticesAndClassifyParallelEdges() {
        var discoveries: [Int] = []
        var tree: [Int] = []
        var back: [Int] = []
        var forward: [Int] = []
        let strategy = TraversalBasedConnectedProperty<Input, OrderedDepthFirstSearch<Input>>.dfs().observing { event in
            switch event {
                case .vertexDiscovered(let vertex): discoveries.append(vertex)
                case .treeEdgeTraversed(let edge): tree.append(edge)
                case .backEdgeTraversed(let edge): back.append(edge)
                case .forwardEdgeTraversed(let edge): forward.append(edge)
                default: break
            }
        }
        #expect(Self.trail.eulerian.hasPath(using: strategy))
        #expect(discoveries == [0, 1, 2])
        #expect(tree == [0, 3])
        #expect(back == [2, 4])
        #expect(forward == [1])
    }

    @Test(arguments: ["default", "bfs", "dfs"])
    func aCancelledConnectivityCheckStopsReadingTheBufferedRow(strategy: String) async {
        await Task {
            let input = Self.trail
            var reads: [Int] = []
            input.onRead = { edge in
                reads.append(edge)
                withUnsafeCurrentTask { $0?.cancel() }
            }
            let result = try? input.withTaskCancellation { graph in
                let connected: Bool
                switch strategy {
                    case "bfs": connected = graph.eulerian.hasPath(using: .bfs())
                    case "dfs": connected = graph.eulerian.hasPath(using: .dfs())
                    default: connected = graph.eulerian.hasPath()
                }
                #expect(!connected)
                return connected
            }
            #expect(result == nil)
            #expect(reads == [0])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func preservesTheListingAndParallelEdges() throws {
            let input = Self.trail
            var examined: [Int] = []
            var added: [Int] = []
            let answer = input.eulerian.path(
                using: .hierholzer().observing { event in
                    if case .vertexExamined(let vertex) = event { examined.append(vertex) }
                    if case .edgeAddedToPath(let edge) = event { added.append(edge) }
                }
            )
            let path = try #require(answer)
            #expect(path.vertices == [0, 1, 0, 1, 2, 2])
            #expect(path.edges == [0, 2, 1, 3, 4])
            #expect(added == path.edges)
            #expect(Array(examined.prefix(4)) == [3, 1, 0, 2])
            #expect(input.listings == 1)
            #expect(input.outgoing == [3, 1, 0, 2])
        }

        @Test func followsEitherOrientationOfOriginalEdges() throws {
            let input = Self.circuit
            let graph = input.undirected()
            let answer = try #require(graph.eulerian.cycle())
            #expect(answer.vertices.first == 1 && answer.vertices.last == 1)
            #expect(answer.edges.map(\.base).sorted() == [0, 1, 2, 3])
            for (i, edge) in answer.edges.enumerated() {
                #expect(graph.source(of: edge) == answer.vertices[i])
                #expect(graph.destination(of: edge) == answer.vertices[i + 1])
            }
            #expect(input.listings == 1)
            #expect(input.outgoing == [3, 1, 0, 2])
            #expect(input.incoming == [3, 1, 0, 2])
        }
    #endif
}

extension SinglePassEulerianTests {
    private final class Listed: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        let input = Input([(0, 1), (1, 2), (2, 0), (1, 1)])
        func vertices() -> [Int] { [0, 1, 2] }
        func edges() -> Range<Int> { input.arcs.indices }
        func outgoingEdges(of vertex: Int) -> [Int] { input.outgoingEdges(of: vertex) }
        func incomingEdges(of vertex: Int) -> [Int] { input.incomingEdges(of: vertex) }
        func source(of edge: Int) -> Int? { input.source(of: edge) }
        func destination(of edge: Int) -> Int? { input.destination(of: edge) }
    }

    @Test func splitDirectionsKeepEveryEulerianIncidence() {
        func graph(_ mask: Int) -> UndirectedGraphView<FilteredGraphView<UndirectedGraphView<Listed>>> {
            Listed().undirected().filterEdges { mask & (1 << (2 * $0.base + ($0.flipped ? 1 : 0))) != 0 }.undirected()
        }
        // Two roads and both orientations of a loop give degrees 1, 5 and 2.
        #expect(graph(216).eulerian.hasPath())
        #expect(!graph(30).eulerian.hasCycle())
        #expect(!graph(96).eulerian.hasPath())
        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            #expect(graph(216).eulerian.cycle(using: .hierholzer()) == nil)
            let path = graph(216).eulerian.path(using: .hierholzer())
            let ids = path?.edges.map { 2 * $0.base.base + ($0.base.flipped ? 1 : 0) }
            #expect(ids?.sorted() == [3, 4, 6, 7])
        #endif
    }
}
