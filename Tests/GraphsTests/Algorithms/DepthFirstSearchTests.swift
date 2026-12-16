import Testing

@testable import Graphs

struct DepthFirstSearchTests {

    @Test func retainedVisitsExposeTheSamePropertiesAsDirectAccessors() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let leaf = graph.addVertex()
        let isolated = graph.addVertex()
        let edge = graph.addEdge(from: root, to: leaf)
        let visits = Array(DepthFirstSearch(on: graph, from: root))
        let first = try #require(visits.first)
        let last = try #require(visits.last)
        #expect(first.propertyMap[root][first.finishTimeProperty] == .undiscovered)
        #expect(last.propertyMap[root][last.finishTimeProperty] == .finished(4))
        #expect(first.propertyMap[leaf][first.predecessorEdgeProperty] == edge)
        #expect(first.propertyMap[leaf][first.depthProperty] == 1)
        for visit in visits {
            for vertex in [root, leaf, isolated] {
                let properties = visit.propertyMap[vertex]
                #expect(properties[visit.discoveryTimeProperty] == visit.discoveryTime(of: vertex))
                #expect(properties[visit.finishTimeProperty] == visit.finishTime(of: vertex))
                #expect(properties[visit.depthProperty] == visit.depth(of: vertex))
                #expect(properties[visit.predecessorEdgeProperty] == visit.predecessorEdge(of: vertex))
            }
        }
    }

    @Test func callerSuppliedPropertyKeysAreUsedEvenForAnExistingSnapshot() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let visit = try #require(DepthFirstSearch(on: graph, from: root).first { _ in true })
        let custom = DepthFirstSearch<AdjacencyList>.Result(
            source: root,
            currentVertex: root,
            discoveryTimeProperty: visit.finishTimeProperty,
            finishTimeProperty: visit.discoveryTimeProperty,
            predecessorEdgeProperty: visit.predecessorEdgeProperty,
            depthProperty: visit.depthProperty,
            propertyMap: visit.propertyMap
        )
        #expect(custom.discoveryTime(of: root) == .finished(2))
        #expect(custom.finishTime(of: root) == .discovered(1))
        #expect(custom.depth() == 0)
        #expect(custom.predecessorEdge(of: root) == nil)
    }

    // MARK: - Test Graphs

    func createTreeGraph() -> AdjacencyList {
        var graph = AdjacencyList()

        let root = graph.addVertex { $0.label = "root" }
        let a = graph.addVertex { $0.label = "a" }
        let b = graph.addVertex { $0.label = "b" }
        let c = graph.addVertex { $0.label = "c" }
        let d = graph.addVertex { $0.label = "d" }

        graph.addEdge(from: root, to: a)
        graph.addEdge(from: root, to: c)
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: c, to: d)

        return graph
    }

    func createComplexTreeGraph() -> AdjacencyList {
        var graph = AdjacencyList()

        let root = graph.addVertex { $0.label = "root" }
        let a = graph.addVertex { $0.label = "a" }
        let b = graph.addVertex { $0.label = "b" }
        let c = graph.addVertex { $0.label = "c" }
        let d = graph.addVertex { $0.label = "d" }
        let e = graph.addVertex { $0.label = "e" }
        let f = graph.addVertex { $0.label = "f" }
        let g = graph.addVertex { $0.label = "g" }

        graph.addEdge(from: root, to: a)
        graph.addEdge(from: root, to: b)
        graph.addEdge(from: a, to: c)
        graph.addEdge(from: a, to: d)
        graph.addEdge(from: b, to: d)
        graph.addEdge(from: b, to: e)
        graph.addEdge(from: c, to: f)
        graph.addEdge(from: d, to: f)
        graph.addEdge(from: d, to: g)
        graph.addEdge(from: e, to: g)

        return graph
    }

    func createCyclicGraph() -> AdjacencyList {
        var graph = AdjacencyList()

        let a = graph.addVertex { $0.label = "a" }
        let b = graph.addVertex { $0.label = "b" }
        let c = graph.addVertex { $0.label = "c" }

        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        graph.addEdge(from: c, to: a)

        return graph
    }

    // MARK: - Core Behavior

    @Test func reconstructsPathsFromPredecessorEdges() {
        let graph = createTreeGraph()

        let root = graph.findVertex(labeled: "root")!
        let a = graph.findVertex(labeled: "a")!
        let b = graph.findVertex(labeled: "b")!
        let c = graph.findVertex(labeled: "c")!
        let d = graph.findVertex(labeled: "d")!

        let last = DepthFirstSearch(on: graph, from: root).reduce(into: nil) { $0 = $1 }
        #expect(last?.vertices(to: a, in: graph) == [root, a])
        #expect(last?.vertices(to: b, in: graph) == [root, a, b])
        #expect(last?.vertices(to: c, in: graph) == [root, c])
        #expect(last?.vertices(to: d, in: graph) == [root, c, d])
    }

    @Test func observationSeesPreorderOfVertices() {
        let graph = createComplexTreeGraph()

        let root = graph.findVertex(labeled: "root")!

        var discovered: [Any] = []
        var examined: [Any] = []
        DepthFirstSearch(on: graph, from: root)
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexDiscovered) {
                discovered.append($0)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexExamined) {
                examined.append($0)
            }
            .forEach { _ in }
        #expect(discovered.count == 8)
        #expect(examined.count == 8)
    }

    @Test func traversalWrapperReturnsVerticesPreorderAndEdgesInAdjacencyOrder() {
        let graph = createTreeGraph()

        let root = graph.findVertex(labeled: "root")!
        let a = graph.findVertex(labeled: "a")!
        let b = graph.findVertex(labeled: "b")!
        let c = graph.findVertex(labeled: "c")!
        let d = graph.findVertex(labeled: "d")!

        let edges = Array(graph.edges())
        let ra = edges.first { graph.source(of: $0) == root && graph.destination(of: $0) == a }!
        let rc = edges.first { graph.source(of: $0) == root && graph.destination(of: $0) == c }!
        let ab = edges.first { graph.source(of: $0) == a && graph.destination(of: $0) == b }!
        let cd = edges.first { graph.source(of: $0) == c && graph.destination(of: $0) == d }!

        let result = graph.traverse(from: root, using: .dfs())
        #expect(result.vertices == [root, a, b, c, d])
        #expect(result.edges == [ra, rc, ab, cd])
    }

    @Test func traversalWrapperReturnsVerticesPostorderAndEdgesInAdjacencyOrder() {
        let graph = createTreeGraph()

        let root = graph.findVertex(labeled: "root")!
        let a = graph.findVertex(labeled: "a")!
        let b = graph.findVertex(labeled: "b")!
        let c = graph.findVertex(labeled: "c")!
        let d = graph.findVertex(labeled: "d")!

        let edges = Array(graph.edges())
        let ra = edges.first { graph.source(of: $0) == root && graph.destination(of: $0) == a }!
        let rc = edges.first { graph.source(of: $0) == root && graph.destination(of: $0) == c }!
        let ab = edges.first { graph.source(of: $0) == a && graph.destination(of: $0) == b }!
        let cd = edges.first { graph.source(of: $0) == c && graph.destination(of: $0) == d }!

        let result = graph.traverse(from: root, using: .dfs(order: .postorder))
        #expect(result.vertices == [b, a, d, c, root])
        #expect(result.edges == [ra, rc, ab, cd])
    }

    @Test func classificationDetectsBackEdgesInCycles() {
        let graph = createCyclicGraph()

        let a = graph.findVertex(labeled: "a")!

        var backEdges: [Any] = []
        var treeEdges: [Any] = []
        DepthFirstSearch(on: graph, from: a)
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.treeEdgeTraversed) {
                treeEdges.append($0)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.backEdgeTraversed) {
                backEdges.append($0)
            }
            .forEach { _ in }

        #expect(backEdges.count == 1)
        #expect(treeEdges.count == 2)
    }

    // MARK: - Multi-Backend Coverage

    @Test func visitsAllReachableVertices_allBackends() {
        func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
        where
            G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
            G.VertexDescriptor: Hashable
        {
            let a = graph.addVertex { $0.label = "a" }
            let b = graph.addVertex { $0.label = "b" }
            let c = graph.addVertex { $0.label = "c" }
            let isolated = graph.addVertex { $0.label = "x" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            let result = graph.traverse(from: a, using: .dfs())
            #expect(result.vertices.count == 3, "[\(backend)] reachable count")
            #expect(!result.vertices.contains(isolated), "[\(backend)] isolated vertex must not appear")
        }
        var g1 = AdjacencyList()
        check(&g1, "default")
        var g4 = AdjacencyMatrix()
        check(&g4, "Matrix")
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
            check(&g2, "CSR")
            var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
            check(&g3, "COO")
        #endif
    }

    @Test func preorderBeforeChildren_allBackends() {
        func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
        where
            G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
            G.VertexDescriptor: Hashable
        {
            let root = graph.addVertex { $0.label = "root" }
            let child = graph.addVertex { $0.label = "child" }
            let leaf = graph.addVertex { $0.label = "leaf" }
            graph.addEdge(from: root, to: child)
            graph.addEdge(from: child, to: leaf)
            let result = graph.traverse(from: root, using: .dfs())
            let idx = { result.vertices.firstIndex(of: $0)! }
            #expect(idx(root) < idx(child), "[\(backend)] root before child in preorder")
            #expect(idx(child) < idx(leaf), "[\(backend)] child before leaf in preorder")
        }
        var g1 = AdjacencyList()
        check(&g1, "default")
        var g4 = AdjacencyMatrix()
        check(&g4, "Matrix")
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
            check(&g2, "CSR")
            var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
            check(&g3, "COO")
        #endif
    }

    @Test func singleVertex_allBackends() {
        func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
        where
            G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
            G.VertexDescriptor: Hashable
        {
            let a = graph.addVertex()
            let result = graph.traverse(from: a, using: .dfs())
            #expect(result.vertices == [a], "[\(backend)]")
        }
        var g1 = AdjacencyList()
        check(&g1, "default")
        var g4 = AdjacencyMatrix()
        check(&g4, "Matrix")
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
            check(&g2, "CSR")
            var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
            check(&g3, "COO")
        #endif
    }

    // MARK: - Observation Support

    /// Exercises all DFS events through two composed observation groups.
    ///
    /// Graph: a→b, b→c, b→a, a→c, a→d, d→c — covers all reachable edge classifications.
    ///
    /// The tree consists of a→b, b→c and a→d. When a resumes, a→c is a forward edge.
    @Test func composedObservationsReceiveAllEvents() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        let d = graph.addVertex { $0.label = "D" }
        graph.addEdge(from: a, to: b)  // tree edge
        graph.addEdge(from: b, to: c)  // tree edge (c is WHITE when b processes it)
        graph.addEdge(from: b, to: a)  // back edge (a is GRAY when b processes it)
        graph.addEdge(from: a, to: c)  // forward edge (c finished below b)
        graph.addEdge(from: a, to: d)  // tree edge
        graph.addEdge(from: d, to: c)  // cross edge (c is BLACK; d.discTime > c.discTime)

        var discovered1 = 0
        var discovered2 = 0
        var examined1 = 0
        var examined2 = 0
        var examEdge1 = 0
        var examEdge2 = 0
        var tree1 = 0
        var tree2 = 0
        var back1 = 0
        var back2 = 0
        var forward1 = 0
        var forward2 = 0
        var cross1 = 0
        var cross2 = 0
        var finished1 = 0
        var finished2 = 0

        typealias Cases = DepthFirstSearch<AdjacencyList>.EventCases
        DepthFirstSearch(on: graph, from: a)
            .observing(Cases.vertexDiscovered) { _ in discovered1 += 1 }
            .observing(Cases.vertexExamined) { _ in examined1 += 1 }
            .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
            .observing(Cases.treeEdgeTraversed) { _ in tree1 += 1 }
            .observing(Cases.backEdgeTraversed) { _ in back1 += 1 }
            .observing(Cases.forwardEdgeTraversed) { _ in forward1 += 1 }
            .observing(Cases.crossEdgeTraversed) { _ in cross1 += 1 }
            .observing(Cases.vertexFinished) { _ in finished1 += 1 }
            .observing(Cases.vertexDiscovered) { _ in discovered2 += 1 }
            .observing(Cases.vertexExamined) { _ in examined2 += 1 }
            .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
            .observing(Cases.treeEdgeTraversed) { _ in tree2 += 1 }
            .observing(Cases.backEdgeTraversed) { _ in back2 += 1 }
            .observing(Cases.forwardEdgeTraversed) { _ in forward2 += 1 }
            .observing(Cases.crossEdgeTraversed) { _ in cross2 += 1 }
            .observing(Cases.vertexFinished) { _ in finished2 += 1 }
            .forEach { _ in }

        #expect(discovered1 == 4, "vertexDiscovered fires for a, b, c, d")
        #expect(discovered2 == 4)
        #expect(examined1 == 4, "vertexExamined fires for each vertex when processing its edges")
        #expect(examined2 == 4)
        #expect(examEdge1 == 6, "edgeExamined fires for all 6 edges")
        #expect(examEdge2 == 6)
        #expect(tree1 == 3)
        #expect(tree2 == 3)
        #expect(back1 == 1, "b→a returns to an active ancestor")
        #expect(back2 == 1)
        #expect(forward1 == 1, "a→c reaches a finished descendant")
        #expect(forward2 == 1)
        #expect(cross1 == 1, "d→c reaches a finished sibling subtree")
        #expect(cross2 == 1)
        #expect(finished1 == 4, "vertexFinished fires for all 4 vertices")
        #expect(finished2 == 4)
        // Both composed observation groups must see identical event counts.
        #expect(discovered1 == discovered2)
        #expect(examined1 == examined2)
        #expect(examEdge1 == examEdge2)
        #expect(tree1 == tree2)
        #expect(back1 == back2)
        #expect(forward1 == forward2)
        #expect(cross1 == cross2)
        #expect(finished1 == finished2)
    }

    // MARK: - Result Context API Coverage

    /// `discoveryTime(of:)` and `finishTime(of:)` return the DFS timestamps stored in the
    /// result property map. For the chain a→b→c: a is discovered first and finished last,
    /// c is discovered last and finished first — the classic bracket property of DFS.
    @Test func dfsResultRecordsDiscoveryAndFinishTimes() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)

        let result = DepthFirstSearch(on: graph, from: a).reduce(into: nil) { $0 = $1 }
        guard let r = result else {
            Issue.record("DFS result must not be nil")
            return
        }

        let da = r.discoveryTime(of: a)
        let db = r.discoveryTime(of: b)
        let dc = r.discoveryTime(of: c)
        let fa = r.finishTime(of: a)
        let fb = r.finishTime(of: b)
        let fc = r.finishTime(of: c)

        // Discovery order: a → b → c (deepening)
        #expect(da < db, "a must be discovered before b")
        #expect(db < dc, "b must be discovered before c")

        // Finish order: c → b → a (backtracking)
        #expect(fc < fb, "c must finish before b")
        #expect(fb < fa, "b must finish before a")
    }

    /// `predecessor(of:in:)` and `edges(to:in:)` allow explicit path reconstruction on
    /// the DFS result, independent of whichever vertex is currently active.
    @Test func dfsResultProvidesExplicitVertexPathReconstruction() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)

        let result = DepthFirstSearch(on: graph, from: a).reduce(into: nil) { $0 = $1 }
        guard let r = result else {
            Issue.record("DFS result must not be nil")
            return
        }

        #expect(r.predecessor(of: a, in: graph) == nil, "source has no predecessor")
        #expect(r.predecessor(of: b, in: graph) == a, "b's predecessor is a")
        #expect(r.predecessor(of: c, in: graph) == b, "c's predecessor is b")
        #expect(r.edges(to: c, in: graph).count == 2, "path a→b→c uses 2 edges")
        #expect(r.edges(to: a, in: graph).isEmpty, "path to source uses 0 edges")
    }

    /// `depth()` on the DFS result returns the depth of `currentVertex` (using finish order).
    /// The DFS iterator yields results when vertices FINISH (postorder), so the deepest leaf
    /// finishes first (depth 2) and the source finishes last (depth 0).
    @Test func dfsResultDepthIsAccessibleDuringIteration() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)

        var depths: [UInt] = []
        DepthFirstSearch(on: graph, from: a).forEach { result in
            depths.append(result.depth())
        }

        // DFS yields in postorder: c finishes first (depth 2), then b (1), then a (0)
        #expect(depths.first == 2, "deepest leaf (first to finish) has depth 2")
        #expect(depths.last == 0, "source vertex (last to finish) has depth 0")
        #expect(depths.max() == 2, "chain a→b→c has maximum depth 2")
        #expect(depths.count == 3, "three distinct vertices have their depths recorded")
    }

    /// `DFSTime` is `Comparable` and `ExpressibleByIntegerLiteral`.
    /// Integer literals produce `.discovered(n)` and the comparison order is:
    /// `.undiscovered` < `.discovered` < `.finished`.
    @Test func dfsTimeComparableAndIntegerLiteral() {
        let undiscovered = DepthFirstSearch<AdjacencyList>.Time.undiscovered
        let discovered2 = DepthFirstSearch<AdjacencyList>.Time.discovered(2)
        let finished3 = DepthFirstSearch<AdjacencyList>.Time.finished(3)
        let fromLiteral: DepthFirstSearch<AdjacencyList>.Time = 5  // integerLiteral init

        // Ordering
        #expect(undiscovered < discovered2, "undiscovered < discovered(2)")
        #expect(undiscovered < finished3, "undiscovered < finished(3)")
        #expect(discovered2 < finished3, "discovered(2) < finished(3)")
        #expect(!(finished3 < undiscovered), "finished(3) is NOT < undiscovered")
        #expect(!(discovered2 < undiscovered), "discovered(2) is NOT < undiscovered")

        // Integer literal creates a .discovered time
        if case .discovered(let v) = fromLiteral {
            #expect(v == 5, "integerLiteral 5 produces .discovered(5)")
        } else {
            Issue.record("integerLiteral should produce .discovered time")
        }
    }

    // MARK: - Edge Cases

    /// A self-loop (a → a) must be classified as a back edge, not a tree edge,
    /// and must not cause DFS to visit `a` more than once.
    ///
    /// DFS colors vertices gray on first discovery. When examining `a`'s outgoing edges,
    /// the self-loop points back to a gray vertex — so it emits `backEdgeTraversed` and
    /// is skipped, preventing an infinite recursion.
    @Test func selfLoopIsBackEdgeAndDoesNotRevisitVertex() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        graph.addEdge(from: a, to: a)  // self-loop
        graph.addEdge(from: a, to: b)

        var backEdges: [Any] = []
        var treeEdges: [Any] = []
        DepthFirstSearch(on: graph, from: a)
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.treeEdgeTraversed) {
                treeEdges.append($0)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.backEdgeTraversed) {
                backEdges.append($0)
            }
            .forEach { _ in }

        let result = graph.traverse(from: a, using: .dfs())
        #expect(result.vertices.count == 2, "DFS must visit exactly 2 vertices (a and b), not revisit a via self-loop")
        #expect(backEdges.count >= 1, "The self-loop a→a must be classified as a back edge")
        #expect(treeEdges.count == 1, "Only the tree edge a→b should be a tree edge")
    }

    /// Two parallel edges a → b must not cause DFS to visit `b` more than once.
    ///
    /// Once `b` is colored gray (discovered), the second parallel edge from `a` to `b`
    /// is observed as a forward/cross edge and `b` is not pushed onto the DFS stack again.
    @Test func parallelEdgesVisitDestinationOnce() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: b)  // duplicate edge
        graph.addEdge(from: a, to: c)

        let result = graph.traverse(from: a, using: .dfs())
        #expect(result.vertices.count == 3, "DFS must visit each vertex exactly once despite parallel edges")
        #expect(Set(result.vertices) == Set([a, b, c]))
    }

    /// Parallel edges a → b (two edges) must emit `treeEdgeTraversed` exactly once for `b`.
    ///
    /// The first accepted edge discovers the child; the next reaches a finished descendant.
    @Test func parallelEdgesFireTreeEdgeOncePerDestination() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: b)  // parallel edge to same destination

        var treeEdgeCount = 0
        var examineEdgeCount = 0
        DepthFirstSearch(on: graph, from: a)
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.edgeExamined) { _ in
                examineEdgeCount += 1
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.treeEdgeTraversed) { _ in
                treeEdgeCount += 1
            }
            .forEach { _ in }

        #expect(examineEdgeCount == 2, "edgeExamined fires for every edge including parallel ones")
        #expect(treeEdgeCount == 1, "treeEdgeTraversed fires only once for b despite two parallel edges")
    }

    /// When the traversal policy vetoes the first parallel edge to a white vertex, the second
    /// parallel edge must still be presented to the policy and, if accepted, must
    /// result in the destination being visited.
    ///
    /// Regression test for the ordering bug where `pendingWhite.insert` ran before the
    /// veto check, permanently blocking all parallel edges once any one was rejected.
    @Test func shouldTraverseVetoOnFirstParallelEdgeAllowsSecondParallelEdge() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: b)  // parallel edge

        // Reject the first policy call (first parallel edge), accept the second.
        var vetoCallCount = 0
        var bDiscovered = false
        var treeEdgeCount = 0
        DepthFirstSearch(on: graph, from: a)
            .allowingTraversal { _ in
                vetoCallCount += 1
                return vetoCallCount > 1
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexDiscovered) { vertex in
                if vertex == b { bDiscovered = true }
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.treeEdgeTraversed) { _ in
                treeEdgeCount += 1
            }
            .forEach { _ in }

        #expect(bDiscovered, "b must be visited via the second parallel edge despite e1 being vetoed")
        #expect(treeEdgeCount == 1, "treeEdgeTraversed fires once via the accepted second parallel edge")
    }
    @Test func pendingSiblingBecomesADescendantWithOnePredecessor() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let first = graph.addVertex()
        let sibling = graph.addVertex()
        graph.addEdge(from: root, to: first)
        let shortcut = graph.addEdge(from: root, to: sibling)
        let descendant = graph.addEdge(from: first, to: sibling)
        var tree: [AdjacencyList.EdgeDescriptor] = []
        var forward: [AdjacencyList.EdgeDescriptor] = []
        let snapshots = Array(
            DepthFirstSearch(on: graph, from: root)
                .observing(DepthFirstSearch<AdjacencyList>.EventCases.treeEdgeTraversed) { tree.append($0) }
                .observing(DepthFirstSearch<AdjacencyList>.EventCases.forwardEdgeTraversed) { forward.append($0) }
        )
        let firstFinish = try #require(snapshots.first)
        let lastFinish = try #require(snapshots.last)
        #expect(tree.count == 2)
        let expectedForward = try #require(shortcut)
        #expect(forward == [expectedForward])
        #expect(lastFinish.predecessorEdge(of: sibling) == descendant)
        #expect(lastFinish.depth(of: sibling) == 2)
        #expect(firstFinish.finishTime(of: root) == .undiscovered)
        #expect(lastFinish.discoveryTime(of: sibling) == .discovered(3))
        #expect(lastFinish.finishTime(of: sibling) == .finished(4))
        #expect(lastFinish.finishTime(of: root) == .finished(6))
    }

}
