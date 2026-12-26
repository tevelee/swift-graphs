#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct DominatorTreeTests {
        @Test func aJoinCanHaveADominatorWithNoDirectEdge() throws {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (4, 3), (4, 4), (3, 4), (9, 4)])
            let tree = try #require(graph.dominatorTree(from: 0))
            #expect(tree.root == 0 && tree.vertexCount == 5)
            let branches = tree.filterVertices { $0 != tree.root }
            #expect(Set(branches.roots()) == [1, 2, 3])
            #expect(branches.ancestorIndex().distance(from: 1, to: 4) == nil)
            #expect(tree.parent(of: 3) == 0)
            #expect(tree.parent(of: 4) == 3)
            #expect(tree.edge(from: 0, to: 3) != nil)
            #expect(!tree.contains(vertex: 9))
            #expect(tree.subtree(rootedAt: 3)?.vertices() == [3, 4])
            #expect(tree.ancestorIndex().lowestCommonAncestor(of: 1, and: 4) == 0)
            let singleton = try #require(InlineGraph(vertices: [7]) { _ in [Int]() }.dominatorTree(from: 7))
            #expect(singleton.vertexCount == 1)
        }

        @Test func aSingleObservedSearchHandlesImplicitCyclesAndRevisesParents() throws {
            // Vertex 3 first appears to require 1. The back edge from 4 bypasses it.
            let rows = [[1, 2], [3], [4], [4, 5], [3], []]
            var reads: [Int] = []
            let graph = LazyIncidenceGraph { (vertex: Int) in
                reads.append(vertex)
                return rows[vertex]
            }
            var discoveries: [Int] = []
            var edgeCount = 0
            let tree = try #require(
                graph.dominatorTree(
                    from: 0,
                    using: .iterative().observing(.vertexDiscovered) { discoveries.append($0) }
                        .observing(.edgeExamined) { _ in edgeCount += 1 }
                )
            )
            #expect(reads == [0, 1, 3, 4, 5, 2])
            #expect(discoveries == reads && edgeCount == 7)
            #expect(tree.parent(of: 3) == 0 && tree.parent(of: 4) == 0)
            #expect(tree.parent(of: 5) == 3)
        }

        @Test func aCancelledSearchCannotPublishAPartialTree() async {
            let task = Task {
                var reads = 0
                let graph = LazyIncidenceGraph { (vertex: Int) in
                    reads += 1
                    if reads == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                    return vertex < 100 ? [vertex + 1] : []
                }
                do {
                    _ = try graph.withTaskCancellation { $0.dominatorTree(from: 0) }
                    return false
                } catch is CancellationError {
                    return reads == 3
                } catch {
                    return false
                }
            }
            #expect(await task.value)
        }

        @Test func aTerminalJoinIsARootEvenWhenItIsNotAnEntry() throws {
            let graph = InlineGraph(edges: [(0, 2), (1, 2)])
            let forest = try #require(graph.dominatorForest(from: [0, 1]))
            let join = try #require(forest.tree(containing: 2))
            #expect(join.root == 2)
            #expect(join.vertexCount == 1)
        }

        @Test func multipleEntrancesCanLeaveAJoinWithoutAStrictDominator() throws {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4), (4, 2), (9, 8)])
            var seen: [Int] = []
            let forest = try #require(
                graph.dominatorForest(from: [0, 1, 0], using: .iterative().observing(.vertexDiscovered) { seen.append($0) })
            )
            #expect(seen == [0, 1, 2, 3, 4])
            #expect(forest.ancestorIndex().lowestCommonAncestor(of: 0, and: 4) == nil)
            #expect(forest.ancestorIndex().lowestCommonAncestor(of: 3, and: 4) == 3)
            #expect(forest.trees.map(\.root) == [0, 1, 2])
            #expect(forest.trees.map(\.vertexCount) == [1, 1, 3])
            #expect(forest.parent(of: 3) == 2 && forest.parent(of: 4) == 3)
            #expect(graph.dominatorForest(from: [])?.trees.isEmpty == true)
        }

        @Test(arguments: [[0], [0, 1]])
        func everyFourVertexDigraphAgreesWithRemovingEachVertex(entries: [Int]) throws {
            let ids = Array(0 ..< 4)
            let pairs = ids.flatMap { u in ids.filter { $0 != u }.map { v in (u, v) } }
            for mask in 0 ..< 4096 {
                var rows = Array(repeating: [Int](), count: 4)
                for (i, pair) in pairs.enumerated() where mask & (1 << i) != 0 {
                    rows[pair.0].append(pair.1)
                }
                let graph = InlineGraph(vertices: ids) { rows[$0] }
                let forest = try #require(graph.dominatorForest(from: entries))
                func reachable(avoiding excluded: Int) -> Set<Int> {
                    var reached: Set<Int> = []
                    var pending = entries
                    while let vertex = pending.popLast() {
                        if vertex != excluded && reached.insert(vertex).inserted {
                            pending += rows[vertex]
                        }
                    }
                    return reached
                }
                let all = reachable(avoiding: -1)
                #expect(Set(forest.vertices()) == all, "mask \(mask)")
                #expect(forest.trees.reduce(0) { $0 + $1.vertexCount } == all.count)
                for vertex in all {
                    let lost = all.subtracting(reachable(avoiding: vertex))
                    let tree = try #require(forest.tree(containing: vertex))
                    let branch = try #require(tree.subtree(rootedAt: vertex))
                    #expect(Set(branch.vertices()) == lost, "mask \(mask), removed \(vertex)")
                }
            }
        }
    }
#endif
