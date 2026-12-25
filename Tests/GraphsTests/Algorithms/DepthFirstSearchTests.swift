import Testing

@testable import Graphs

struct DepthFirstSearchTests {

    @Test func retainedVisitsExposeTheSamePropertiesAsDirectAccessors() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let leaf = graph.addVertex()
        let isolated = graph.addVertex()
        let edge = graph.addEdge(from: root, to: leaf)
        let visits = Array(DepthFirstSearchVisits(on: graph, from: root))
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
        let visit = try #require(DepthFirstSearchVisits(on: graph, from: root).first { _ in true })
        let custom = DepthFirstSearchVisits<AdjacencyList>.Visit(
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

    // MARK: - Core Behavior

    @Test func observationSeesPreorderOfVertices() {
        var graph = AdjacencyList()

        let root = graph.addVertex()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        let d = graph.addVertex()
        let e = graph.addVertex()
        let f = graph.addVertex()
        let g = graph.addVertex()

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

        let expected = [root, a, c, f, d, g, b, e]
        var discovered: [AdjacencyList.VertexDescriptor] = []
        var examined: [AdjacencyList.VertexDescriptor] = []
        DepthFirstSearchVisits(on: graph, from: root)
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexDiscovered) {
                discovered.append($0)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexExamined) {
                examined.append($0)
            }
            .forEach { _ in }
        #expect(discovered == expected)
        #expect(examined == expected)
    }

    private func connect(
        _ graph: inout AdjacencyList,
        _ source: AdjacencyList.VertexDescriptor,
        _ destination: AdjacencyList.VertexDescriptor
    ) throws -> AdjacencyList.EdgeDescriptor {
        let edge = graph.addEdge(from: source, to: destination)
        return try #require(edge)
    }

    @Test func branchingTreePathsAndTraversalOrders() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        let d = graph.addVertex()
        let ra = try connect(&graph, root, a)
        let rc = try connect(&graph, root, c)
        let ab = try connect(&graph, a, b)
        let cd = try connect(&graph, c, d)

        let preorder = graph.traverse(from: root, using: .dfs())
        let postorder = graph.traverse(from: root, using: .dfs(order: .postorder))
        #expect(preorder.vertices == [root, a, b, c, d])
        #expect(postorder.vertices == [b, a, d, c, root])
        #expect(preorder.edges == [ra, rc, ab, cd])
        #expect(postorder.edges == [ra, rc, ab, cd])

        let results = Array(DepthFirstSearchVisits(on: graph, from: root))
        let last = try #require(results.last)
        for path in [[root, a], [root, a, b], [root, c], [root, c, d]] {
            let destination = try #require(path.last)
            #expect(last.vertices(to: destination, in: graph) == path)
        }
    }

    @Test func classificationDetectsBackEdgesInCycles() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        let ab = try connect(&graph, a, b)
        let bc = try connect(&graph, b, c)
        let ca = try connect(&graph, c, a)

        var backEdges: [AdjacencyList.EdgeDescriptor] = []
        var treeEdges: [AdjacencyList.EdgeDescriptor] = []
        DepthFirstSearchVisits(on: graph, from: a)
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.treeEdgeTraversed) {
                treeEdges.append($0)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.backEdgeTraversed) {
                backEdges.append($0)
            }
            .forEach { _ in }

        #expect(backEdges == [ca])
        #expect(treeEdges == [ab, bc])
    }

    // MARK: - Multi-Backend Coverage

    @Test func traversalOrdersMatchRecursiveDFS() {
        func check<G: TestablePropertyGraph>(_ makeGraph: @autoclosure () -> G, _ backend: String)
        where G.VertexDescriptor: Hashable {
            var singleton = makeGraph()
            let root = singleton.addVertex()
            #expect(singleton.traverse(from: root, using: .dfs()).vertices == [root], "\(backend) singleton")

            var chain = makeGraph()
            let a = chain.addVertex()
            let b = chain.addVertex()
            let c = chain.addVertex()
            _ = chain.addVertex()
            chain.addEdge(from: a, to: b)
            chain.addEdge(from: b, to: c)
            #expect(chain.traverse(from: a, using: .dfs()).vertices == [a, b, c], "\(backend) isolated vertex")

            // Bit 3u + v represents u → v. Insert each row in ascending destination order.
            for mask in 0 ..< 512 {
                var graph = makeGraph()
                let vertices = (0 ..< 3).map { _ in graph.addVertex() }
                for u in vertices.indices {
                    for v in vertices.indices where mask & (1 << (3 * u + v)) != 0 {
                        graph.addEdge(from: vertices[u], to: vertices[v])
                    }
                }
                var preorder: [Int] = []
                var postorder: [Int] = []
                func visit(_ u: Int) {
                    guard !preorder.contains(u) else { return }
                    preorder.append(u)
                    let row = mask >> (3 * u)
                    for v in 0 ..< 3 where row & (1 << v) != 0 { visit(v) }
                    postorder.append(u)
                }
                visit(0)

                let first = graph.traverse(from: vertices[0], using: .dfs())
                let last = graph.traverse(from: vertices[0], using: .dfs(order: .postorder))
                #expect(first.vertices == preorder.map { vertices[$0] }, "\(backend) mask \(mask)")
                #expect(last.vertices == postorder.map { vertices[$0] }, "\(backend) mask \(mask)")
            }
        }
        check(AdjacencyList(), "List")
        check(AdjacencyMatrix(), "Matrix")
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            check(AdjacencyList.CSR.Indexed(), "CSR")
            check(AdjacencyList.COO.Indexed(), "COO")
        #endif
    }

    // MARK: - Observation Support

    /// Exercises all DFS events through two composed observation groups.
    ///
    /// Graph: a→b, b→c, b→a, a→c, a→d, d→c — covers all reachable edge classifications.
    ///
    /// The tree consists of a→b, b→c and a→d. When a resumes, a→c is a forward edge.
    @Test func composedObservationsReceiveAllEvents() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        let d = graph.addVertex()
        let ab = try connect(&graph, a, b)
        let bc = try connect(&graph, b, c)
        let ba = try connect(&graph, b, a)
        let ac = try connect(&graph, a, c)
        let ad = try connect(&graph, a, d)
        let dc = try connect(&graph, d, c)

        enum Event: Equatable {
            case discover(AdjacencyList.VertexDescriptor)
            case examine(AdjacencyList.VertexDescriptor)
            case finish(AdjacencyList.VertexDescriptor)
            case edge(AdjacencyList.EdgeDescriptor)
            case tree(AdjacencyList.EdgeDescriptor)
            case back(AdjacencyList.EdgeDescriptor)
            case forward(AdjacencyList.EdgeDescriptor)
            case cross(AdjacencyList.EdgeDescriptor)
        }
        var first: [Event] = []
        var second: [Event] = []
        typealias Cases = DepthFirstSearch<AdjacencyList>.EventCases
        DepthFirstSearchVisits(on: graph, from: a)
            .observing(Cases.vertexDiscovered) { first.append(.discover($0)) }
            .observing(Cases.vertexExamined) { first.append(.examine($0)) }
            .observing(Cases.edgeExamined) { first.append(.edge($0)) }
            .observing(Cases.treeEdgeTraversed) { first.append(.tree($0)) }
            .observing(Cases.backEdgeTraversed) { first.append(.back($0)) }
            .observing(Cases.forwardEdgeTraversed) { first.append(.forward($0)) }
            .observing(Cases.crossEdgeTraversed) { first.append(.cross($0)) }
            .observing(Cases.vertexFinished) { first.append(.finish($0)) }
            .observing(Cases.vertexDiscovered) { second.append(.discover($0)) }
            .observing(Cases.vertexExamined) { second.append(.examine($0)) }
            .observing(Cases.edgeExamined) { second.append(.edge($0)) }
            .observing(Cases.treeEdgeTraversed) { second.append(.tree($0)) }
            .observing(Cases.backEdgeTraversed) { second.append(.back($0)) }
            .observing(Cases.forwardEdgeTraversed) { second.append(.forward($0)) }
            .observing(Cases.crossEdgeTraversed) { second.append(.cross($0)) }
            .observing(Cases.vertexFinished) { second.append(.finish($0)) }
            .forEach { _ in }

        // Each row is examined as a batch. Classification resumes after each child finishes.
        let expected: [Event] = [
            .discover(a), .examine(a), .edge(ab), .edge(ac), .edge(ad),
            .tree(ab), .discover(b), .examine(b), .edge(bc), .edge(ba),
            .tree(bc), .discover(c), .examine(c), .finish(c), .back(ba), .finish(b),
            .forward(ac), .tree(ad), .discover(d), .examine(d), .edge(dc),
            .cross(dc), .finish(d), .finish(a),
        ]
        #expect(first == expected)
        #expect(second == expected)
    }

    // MARK: - Result Context API Coverage

    @Test func chainResultsRecordTimesDepthsAndPredecessors() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        let ab = try connect(&graph, a, b)
        let bc = try connect(&graph, b, c)

        let results = Array(DepthFirstSearchVisits(on: graph, from: a))
        #expect(results.map(\.currentVertex) == [c, b, a])
        let depths = results.map { $0.depth() }
        #expect(depths == [2, 1, 0])

        let final = try #require(results.last)
        for (index, vertex) in [a, b, c].enumerated() {
            #expect(final.discoveryTime(of: vertex) == .discovered(UInt(index + 1)))
            #expect(final.finishTime(of: vertex) == .finished(UInt(6 - index)))
        }
        #expect(final.predecessor(of: a, in: graph) == nil)
        #expect(final.predecessor(of: b, in: graph) == a)
        #expect(final.predecessor(of: c, in: graph) == b)
        #expect(final.edges(to: c, in: graph) == [ab, bc])
        #expect(final.edges(to: a, in: graph).isEmpty)
    }

    /// `DFSTime` is `Comparable` and `ExpressibleByIntegerLiteral`.
    /// Integer literals produce `.discovered(n)` and the comparison order is:
    /// `.undiscovered` < `.discovered` < `.finished`.
    @Test func dfsTimeComparableAndIntegerLiteral() {
        let undiscovered = DepthFirstSearchVisits<AdjacencyList>.Time.undiscovered
        let discovered2 = DepthFirstSearchVisits<AdjacencyList>.Time.discovered(2)
        let finished3 = DepthFirstSearchVisits<AdjacencyList>.Time.finished(3)
        let fromLiteral: DepthFirstSearchVisits<AdjacencyList>.Time = 5  // integerLiteral init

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
        DepthFirstSearchVisits(on: graph, from: a)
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
        DepthFirstSearchVisits(on: graph, from: a)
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
        DepthFirstSearchVisits(on: graph, from: a)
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
            DepthFirstSearchVisits(on: graph, from: root)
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
