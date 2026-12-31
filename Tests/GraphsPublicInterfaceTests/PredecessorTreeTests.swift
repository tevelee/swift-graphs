import Graphs
import Testing

struct PredecessorTreeTests {
    @Test func savedRoutesKeepOriginalEdges() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
        let paths = graph.shortestPaths(from: 0, using: .bfs())
        let tree: IndexedRootedTree<InlineGraph<Int, SimpleEdge<Int>>> = try #require(paths.tree())
        #expect(Array(tree.edges()) == paths.path(to: 2)?.edges)
    }

    @Test func bothPredecessorProjectionsRequireARootedRelation() {
        // Each vertex has either no parent or one of the three vertices as its parent.
        // Include loops and both orientations, so every candidate is a real edge.
        let vertices = [0, 1, 2]
        let graph = InlineGraph(edges: vertices.flatMap { u in vertices.map { v in (u, v) } })
        let choices: [Int?] = [nil, 0, 1, 2]
        let triples = choices.flatMap { a in choices.flatMap { b in choices.map { c in [a, b, c] } } }
        for parents in triples {
            let valid =
                parents[0] == nil
                && vertices.dropFirst().allSatisfy { vertex in
                    var current = vertex
                    for _ in 1 ..< vertices.count {
                        guard let parent = parents[current] else { return false }
                        if parent == 0 { return true }
                        current = parent
                    }
                    return false
                }
            var predecessors: [Int: SimpleEdge<Int>?] = [:]
            for vertex in vertices {
                let edge = parents[vertex].map { SimpleEdge(source: $0, destination: vertex) }
                predecessors.updateValue(edge, forKey: vertex)
            }
            let row = BoundPaths(
                graph: graph,
                paths: SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
                    source: 0,
                    distances: [0: .finite(0), 1: .finite(0), 2: .finite(0)],
                    predecessors: predecessors,
                    hasNegativeCycle: false
                )
            )
            #expect((row.tree() != nil) == valid, "parents: \(parents)")
            #expect((row.makePredecessorGraph() != nil) == valid, "parents: \(parents)")
        }
    }

    @Test func cancellationCannotTurnAPrefixIntoACompletePredecessorGraph() async {
        await Task {
            let edges = [(0, 1), (1, 2)]
            let saved = InlineGraph(edges: edges).shortestPaths(from: 0, using: .bfs())
            let graph = SelfCancellingGraph(vertexCount: 3, edges: edges, limit: 2)
            _ = try? graph.withTaskCancellation { view in
                let copy = BoundPaths(graph: view, paths: saved.unbound).makePredecessorGraph()
                #expect(Task.isCancelled)
                #expect(copy == nil)
            }
            #expect(graph.progress.listed == 2)
        }.value
    }

    @Test func incompleteOrInvalidRowsDoNotProduceTrees() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 1)])
        let capped = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(1))
        #expect(capped.tree() == nil)
        let cycle = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .finite(2)],
            predecessors: [1: SimpleEdge(source: 2, destination: 1), 2: SimpleEdge(source: 1, destination: 2)],
            hasNegativeCycle: false
        )
        #expect(BoundPaths(graph: graph, paths: cycle).tree() == nil)
        let negative = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0)],
            predecessors: [:],
            hasNegativeCycle: true
        )
        #expect(BoundPaths(graph: graph, paths: negative).tree() == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func dijkstraKeepsOnlyFinalEdgesAndPreservesCosts() throws {
            let graph = WeightedGraph<String, UInt>(vertices: ["island"]) {
                ("S", "T", 10)
                ("S", "A", 2)
                ("A", "T", 7)
                ("A", "T", 1)
            }
            let saved = graph.shortestPaths(from: "S", using: .dijkstra(weight: .value))
            let tree = try #require(saved.tree())
            #expect(tree.parent(of: "T") == "A")
            #expect(tree.depth(of: "T") == 2)
            #expect(saved.distance(to: "T") == .finite(3))
            #expect(tree.depth(of: "island") == nil)
            #expect(Array(tree.edges()) == saved.path(to: "T")?.edges)
            #expect(tree.edges().map { tree[$0] } == [2, 1])
            let rejected = try #require(graph.outgoingEdges(of: "A").first { graph[$0] == 7 })
            #expect(tree.source(of: rejected) == nil)
        }
    #endif

    @Test func indexingSavedPathsNeverExpandsAnotherVertex() throws {
        var reads = 0
        let graph = LazyIncidenceGraph { (v: Int) in
            reads += 1
            return v < 4 ? [v + 1] : []
        }.withVertices(0 ... 5)
        let saved = graph.shortestPaths(from: 0, using: .bfs())
        let before = reads
        let tree = try #require(saved.tree())
        #expect(tree.vertexCount == 5)
        #expect(tree.subtree(rootedAt: 1)?.vertexCount == 4)
        #expect(tree.parent(of: 4) == 3)
        #expect(reads == before)
    }
}

extension PredecessorTreeTests {
    @Test func predecessorProjectionsRequireEveryFiniteVertexExactlyOnce() {
        let edges = [SimpleEdge(source: 0, destination: 1), SimpleEdge(source: 0, destination: 2)]
        let paths = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .finite(1), 3: .infinite],
            predecessors: [1: edges[0], 2: edges[1]],
            hasNegativeCycle: false
        )
        var expansions = 0
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            expansions += 1
            return vertex == 0 ? [1, 2] : []
        }
        // Every list of zero through four reachable descriptors, followed by
        // an unreachable isolate. A valid list is a permutation of the star.
        var listings: [[Int]] = [[]]
        for _ in 0 ... 4 {
            for vertices in listings {
                let bound = BoundPaths(graph: graph.withVertices(vertices + [3]), paths: paths)
                let tree = bound.tree()
                let copy = bound.makePredecessorGraph()
                let valid = vertices.sorted() == [0, 1, 2]
                guard (tree != nil) == valid, (copy != nil) == valid else {
                    Issue.record("Listing \(vertices) should be accepted by both projections only if each reachable vertex occurs once")
                    return
                }
                if let tree, let copy {
                    let children = vertices.filter { $0 != 0 }
                    #expect(tree.outgoingEdges(of: 0).map(\.destination) == children)
                    #expect(Array(copy.vertices()) == vertices)
                    #expect(tree.vertexCount == 3)
                }
            }
            listings = listings.flatMap { prefix in (0 ... 2).map { prefix + [$0] } }
        }
        #expect(expansions == 0)
    }
}
