import Graphs
import Testing

struct DFSInterruptionTests {
    enum Stop: CaseIterable {
        case before, discovery, examination, row, edge, destination, policy, tree, back, finish
    }

    final class Input: BidirectionalGraph, VertexListGraph {
        let stop: Stop?
        var late: [String] = []
        var cancelSource = false
        let arcs = [(0, 1), (0, 1), (1, 0), (2, 2)]

        init(_ stop: Stop? = nil) { self.stop = stop }

        func record(_ name: String, at point: Stop? = nil) {
            if Task.isCancelled { late.append(name) }
            if let point, stop == point { withUnsafeCurrentTask { $0?.cancel() } }
        }

        func vertices() -> [Int] {
            record("vertices")
            return [0, 1, 2]
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            record("row")
            var iterator = arcs.indices.filter { arcs[$0].0 == vertex }.makeIterator()
            return AnyIterator {
                self.record("next", at: .row)
                return iterator.next()
            }
        }

        func outDegree(of vertex: Int) -> Int { arcs.filter { $0.0 == vertex }.count }
        func incomingEdges(of vertex: Int) -> [Int] {
            record("incoming")
            return arcs.indices.filter { arcs[$0].1 == vertex }
        }

        func source(of edge: Int) -> Int? {
            record("source")
            if cancelSource { withUnsafeCurrentTask { $0?.cancel() } }
            return arcs[edge].0
        }

        func destination(of edge: Int) -> Int? {
            record("destination", at: .destination)
            return arcs[edge].1
        }

        func observe(_ event: DepthFirstSearch<CancellableGraphView<Input>>.Event) {
            switch event {
                case .vertexDiscovered: record("discovery", at: .discovery)
                case .vertexExamined: record("examination", at: .examination)
                case .edgeExamined: record("edge", at: .edge)
                case .treeEdgeTraversed: record("tree", at: .tree)
                case .backEdgeTraversed: record("back", at: .back)
                case .vertexFinished: record("finish", at: .finish)
                default: record("classified")
            }
        }
    }

    @Test(arguments: Stop.allCases, [false, true])
    func cancellingAnEventEndsTheSearch(stop: Stop, eager: Bool) async {
        await Task {
            let input = Input(stop)
            let completed = try? input.withTaskCancellation { graph in
                let strategy = DepthFirstSearch<CancellableGraphView<Input>>()
                    .allowingTraversal { _ in
                        input.record("policy", at: .policy)
                        return true
                    }
                    .allowingTraversal { _ in
                        input.record("later policy")
                        return true
                    }
                    .observing(input.observe)
                input.record("begin", at: .before)
                if eager {
                    let result = graph.traverse(from: 0, using: strategy)
                    #expect(result.vertices.isEmpty && result.edges.isEmpty)
                } else {
                    let visits = graph.search(from: 0, using: strategy)
                    #expect(Array(visits).isEmpty)
                }
                return true
            }
            #expect(completed == nil)
            #expect(input.late.isEmpty)
            #expect(Input().traverse(from: 0, using: .dfs()).vertices == [0, 1])
        }.value
    }

    @Test func cancellingTheLeftEdgeSkipsTheRightEdgeAndTheRoot() async {
        await Task {
            let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }
            var edges = 0
            let completed = try? tree.withTaskCancellation { graph in
                let visits = graph.search(
                    from: 0,
                    using: .dfs(order: .inorder).observing { event in
                        if case .edgeExamined = event {
                            edges += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    }
                )
                #expect(Array(visits).isEmpty)
                return true
            }
            #expect(completed == nil && edges == 1)
        }.value
    }

    @Test func pendingVerticesDoNotOutliveCancellation() async {
        await Task {
            let input = Input()
            let completed = try? input.withTaskCancellation { graph in
                let order = DepthFirstOrder<CancellableGraphView<Input>> { _, emit in
                    .init { event in
                        if case .vertexDiscovered(let vertex) = event {
                            emit(vertex)
                            emit(vertex)
                        }
                    }
                }
                let visits = graph.search(from: 0, using: .dfs(order: order))
                let iterator = visits.makeIterator()
                #expect(iterator.next() == 0)
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(iterator.next() == nil)
                #expect(iterator.next() == nil)
                return true
            }
            #expect(completed == nil && input.late.isEmpty)
        }.value
    }

    private final class Vertex: Hashable {
        var cancelOnHash = false
        var hashes = 0
        var stopAt: Int?
        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            defer { hashes += 1 }
            if cancelOnHash || hashes == stopAt { withUnsafeCurrentTask { $0?.cancel() } }
        }
    }

    // Keep graph reads free of hashing so cancellation comes from the DFS maps.
    private struct Singleton: BidirectionalGraph, VertexListGraph {
        let root = Vertex()
        func vertices() -> [Vertex] { [root] }
        func outgoingEdges(of vertex: Vertex) -> [Int] { [] }
        func incomingEdges(of vertex: Vertex) -> [Int] { [] }
        func source(of edge: Int) -> Vertex? { nil }
        func destination(of edge: Int) -> Vertex? { nil }
    }

    @Test(arguments: [false, true])
    func iterativeDeepeningStopsAtEveryVertexHash(eager: Bool) async {
        func run(stopAt: Int?) -> Int {
            let input = Singleton()
            input.root.stopAt = stopAt
            var late = false
            let completed = try? input.withTaskCancellation { graph in
                if eager {
                    let result = graph.traverse(
                        from: input.root,
                        using: .iterativelyDeepeningDFS().observing { _ in
                            if Task.isCancelled { late = true }
                        }
                    )
                    #expect(result.vertices.isEmpty == (stopAt != nil))
                } else {
                    var iterator = graph.search(from: input.root, using: .iterativelyDeepeningDFS()).makeIterator()
                    let first = iterator.next()
                    #expect((first == nil) == (stopAt != nil))
                    if stopAt != nil { #expect(iterator.next() == nil) }
                }
                return true
            }
            #expect((completed == nil) == (stopAt != nil))
            #expect(!late)
            return input.root.hashes
        }

        // Include result deduplication without assuming a fixed hash count.
        let count = run(stopAt: nil)
        #expect(count > 0)
        for index in 0 ..< count {
            await Task { _ = run(stopAt: index) }.value
        }
    }

    @Test func cancelledFinishTimeWriteDoesNotYieldASnapshot() async {
        await Task {
            let input = Singleton()
            let completed = try? input.withTaskCancellation { graph in
                var iterator = DepthFirstSearchVisits<CancellableGraphView<Singleton>>.Iterator(
                    graph: graph,
                    source: input.root,
                    observation: .init { event in
                        if case .vertexFinished = event { input.root.cancelOnHash = true }
                    }
                )
                let first = iterator.next()
                #expect(first == nil)
                #expect(iterator.next() == nil)
                return true
            }
            #expect(completed == nil)
        }.value
    }

    @Test(arguments: [false, true])
    func cancelledMembershipCheckStopsUnobservedDFS(selfLoop: Bool) async {
        await Task {
            let root = Vertex()
            let target = selfLoop ? root : Vertex()
            let input = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in
                target.cancelOnHash = true
                return [target]
            }
            var policies = 0
            let completed = try? input.withTaskCancellation { graph in
                let visits = graph.search(
                    from: root,
                    using: .dfs().allowingTraversal { _ in
                        policies += 1
                        return true
                    }
                )
                var iterator = visits.makeIterator()
                #expect(iterator.next() == nil)
                #expect(iterator.next() == nil)
                return true
            }
            #expect(completed == nil)
            #expect(policies == 0)
        }.value
    }

    @Test func cancelledDestinationLookupSkipsTheTraversalPolicy() async {
        await Task {
            let root = Vertex()
            let target = Vertex()
            typealias Graph = InlineGraph<Vertex, SimpleEdge<Vertex>>
            let input = Graph(edges: [(root, target)])
            var policies = 0
            let completed = try? input.withTaskCancellation { graph in
                var iterator = DepthFirstSearchVisits<CancellableGraphView<Graph>>.Iterator(
                    graph: graph,
                    source: root,
                    observation: .init { event in
                        if case .edgeExamined = event { target.cancelOnHash = true }
                    },
                    shouldTraverse: { _ in
                        policies += 1
                        return true
                    }
                )
                #expect(iterator.next() == nil)
                return true
            }
            #expect(completed == nil)
            #expect(policies == 0)
        }.value
    }

    enum Emission: CaseIterable { case eager, first, duplicate }

    @Test(arguments: Emission.allCases)
    func cancellingDuringReopeningDeduplicationDiscardsResults(emission: Emission) async {
        await Task {
            typealias InputGraph = InlineGraph<Vertex, SimpleEdge<Vertex>>
            let root = Vertex()
            let children = (0 ..< 64).map { _ in Vertex() }
            let input = InputGraph(edges: children.map { (root, $0) })
            let completed = try? input.withTaskCancellation { graph in
                // Emit a batch after all DFS bookkeeping so only result
                // deduplication can hash the root after this point.
                let order = DepthFirstOrder<CancellableGraphView<InputGraph>> { _, emit in
                    .init { event in
                        guard case .vertexFinished(let vertex) = event, vertex === root else { return }
                        root.cancelOnHash = emission != .duplicate
                        emit(root)
                        emit(root)
                        for child in children { emit(child) }
                    }
                }
                let strategy = OrderedDepthFirstSearch(order: order).withinDepth(2, revisiting: .whenShallower)
                if emission == .eager {
                    let result = graph.traverse(from: root, using: strategy)
                    #expect(result.vertices.isEmpty && result.edges.isEmpty)
                } else {
                    let iterator = graph.search(from: root, using: strategy).makeIterator()
                    if emission == .duplicate {
                        #expect(iterator.next() === root)
                        root.cancelOnHash = true
                    }
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                }
                return true
            }
            #expect(completed == nil)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        enum HashStop: CaseIterable { case firstDiscovery, firstFinish, secondDiscovery, secondFinish }

        @Test(arguments: HashStop.allCases)
        func kosarajuStopsAtVisitMapCancellation(stop: HashStop) async {
            await Task {
                let input = Singleton()
                let root = input.root
                root.cancelOnHash = stop == .firstDiscovery
                var late = false
                var transpose = false
                let completed = try? input.withTaskCancellation { graph in
                    let result = graph.stronglyConnectedComponents(
                        using: .kosaraju().observing { event in
                            if Task.isCancelled { late = true }
                            switch event {
                                case .componentStarted:
                                    transpose = true
                                    root.cancelOnHash = stop == .secondDiscovery
                                case .vertexDiscovered:
                                    root.cancelOnHash = transpose ? stop == .secondFinish : stop == .firstFinish
                                default: break
                            }
                        }
                    )
                    #expect(result.components.isEmpty)
                    return true
                }
                #expect(completed == nil)
                #expect(!late)
            }.value
        }

        @Test(arguments: [false, true])
        func kosarajuDiscardsPartialGroups(cancelInTranspose: Bool) async {
            await Task {
                let input = Input()
                input.cancelSource = cancelInTranspose
                var finished = 0
                let completed = try? input.withTaskCancellation { graph in
                    let result = graph.stronglyConnectedComponents(
                        using: .kosaraju().observing { event in
                            input.record("component event")
                            if case .componentFinished = event {
                                finished += 1
                                if !cancelInTranspose { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                    )
                    #expect(result.components.isEmpty)
                    return true
                }
                #expect(completed == nil && input.late.isEmpty)
                #expect(finished == (cancelInTranspose ? 0 : 1))
            }.value
        }
    #endif
}
