import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct ViewDiagnosticTests {
    @Test func connectivityNeedsAVertexList() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = LazyIncidenceGraph { (v: Int) in v == 0 ? [1] : [] }
                _ = graph.withVertices([0, 1]).isConnected()
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = LazyIncidenceGraph { (v: Int) in v == 0 ? [1] : [] }
                _ = graph.isConnected()
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() {
                let graph = LazyIncidenceGraph { (v: Int) in v == 0 ? [1] : [] }
                _ = graph.isConnected()
                          ˄
                          ╰─ error: referencing instance method 'isConnected()' on 'IncidenceGraph' \
            requires that 'LazyIncidenceGraph<Int, SimpleEdge<Int>, LazyMapSequence<[Int], SimpleEdge<Int>>>' conform to 'VertexListGraph'
            }
            """
        }
    }

    @Test func filteringCanRemoveTheRoot() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let tree = InlineGraph(edges: [(0, 1), (0, 2)]).rooted(at: 0)!
                _ = tree.memoized().root
                _ = tree.filterVertices { $0 != 0 }.vertices()
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() {
                let tree = InlineGraph(edges: [(0, 1), (0, 2)]).rooted(at: 0)!
                _ = tree.filterVertices { $0 != 0 }.root
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() {
                let tree = InlineGraph(edges: [(0, 1), (0, 2)]).rooted(at: 0)!
                _ = tree.filterVertices { $0 != 0 }.root
                                                    ˄
                                                    ╰─ error: value of type 'FilteredGraphView<IndexedRootedTree<InlineGraph<Int, SimpleEdge<Int>>>>' \
            has no member 'root'
            }
            """
        }
    }

    @Test func cuttingBinaryTreeEdgesCanCreateAForest() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let tree = LazyBinaryTree(root: 1) { ($0 * 2, $0 * 2 + 1) }.indexed(throughDepth: 2)
                let cut = tree.filterEdges { $0.destination != 2 }
                _ = tree.mirrored().inorder()
                _ = cut.rightEdge(of: 1)
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() {
                let tree = LazyBinaryTree(root: 1) { ($0 * 2, $0 * 2 + 1) }.indexed(throughDepth: 2)
                let cut = tree.filterEdges { $0.destination != 2 }
                _ = cut.inorder()
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() {
                let tree = LazyBinaryTree(root: 1) { ($0 * 2, $0 * 2 + 1) }.indexed(throughDepth: 2)
                let cut = tree.filterEdges { $0.destination != 2 }
                _ = cut.inorder()
                        ˄
                        ╰─ error: value of type 'FilteredGraphView<IndexedRootedTree<LazyBinaryTree<Int>>>' has no member 'inorder'
            }
            """
        }
    }

    @Test func mutateTheBaseBeforeFiltering() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                var graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
                graph.remove(vertex: 1)
                _ = graph.filterVertices { $0 != 2 }.vertices()
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
                var view = graph.filterVertices { $0 != 2 }
                view.remove(vertex: 1)
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() {
                let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
                var view = graph.filterVertices { $0 != 2 }
                view.remove(vertex: 1)
                     ˄
                     ╰─ error: value of type 'FilteredGraphView<WeightedGraph<Int, UInt>>' (aka 'FilteredGraphView<KeyedGraph<Int, NoValue, UInt>>') \
            has no member 'remove'
            }
            """
        }
    }
}
