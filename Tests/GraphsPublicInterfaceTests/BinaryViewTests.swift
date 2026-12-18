import Graphs
import Testing

struct BinaryViewTests {
    private enum Fee: EdgeProperty { static let defaultValue = 0 }
    private enum Label: VertexProperty { static let defaultValue = 0 }

    @Test func viewsReadBothPositionsFromOneGeneration() throws {
        var expanded: [Int] = []
        let tree = LazyBinaryTree(root: 0) { vertex in
            expanded.append(vertex)
            return vertex == 0 ? (1, 2) : (nil, nil)
        }
        let left = SimpleEdge(source: 0, destination: 1)
        let right = SimpleEdge(source: 0, destination: 2)

        func check<G: BinaryIncidenceGraph>(_ graph: G, leftVisible: Bool = true, rightVisible: Bool = true)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
            expanded.removeAll()
            let pair = graph.binaryEdges(of: 0)
            #expect(pair.left == (leftVisible ? left : nil))
            #expect(pair.right == (rightVisible ? right : nil))
            #expect(expanded == [0], "\(G.self)")
        }

        check(tree.orderingOutgoingEdges { $0.destination > $1.destination })
        check(tree.withVertexProperty(for: Label.self) { vertex, _ in vertex })
        check(tree.withEdgeProperty(for: Fee.self) { edge, _ in edge.destination })
        try tree.withTaskCancellation { check($0) }
        for edges in [[left, right], [right], [left], []] {
            check(tree.filterEdges { edges.contains($0) }, leftVisible: edges.contains(left), rightVisible: edges.contains(right))
            check(tree.retainingEdges(edges), leftVisible: edges.contains(left), rightVisible: edges.contains(right))
        }
        check(tree.induced(by: [0, 2]), leftVisible: false)
        let finite = tree.induced(by: [0, 1, 2])
        check(try #require(finite.rootedForest()))
        check(try #require(finite.bipartiteView { $0 == 0 ? .left : .right }))
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            check(try #require(finite.acyclicView()))
        #endif
    }

    @Test func memoizedPositionsShareOneFilteredRowUntilInvalidated() {
        var checked: [Int] = []
        let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }
        let view = tree.filterVertices { vertex in
            checked.append(vertex)
            return vertex != 1
        }.memoized()
        #expect(view.leftEdge(of: 0) == nil)
        #expect(view.rightEdge(of: 0)?.destination == 2)
        #expect(checked == [0, 1, 2])
        view.invalidate()
        #expect(view.binaryEdges(of: 0).right?.destination == 2)
        #expect(checked == [0, 1, 2, 0, 1, 2])
    }

    @Test func inorderExpandsOnlyVisibleVerticesOnceThroughComposedViews() {
        var expanded: [Int] = []
        let tree = LazyBinaryTree(root: 1) { vertex in
            expanded.append(vertex)
            return (vertex * 2, vertex * 2 + 1)
        }
        let view = tree.withEdgeProperty(for: Fee.self) { edge, _ in edge.destination }
            .orderingOutgoingEdges { $0.destination > $1.destination }
            .induced(by: [1, 3, 6, 7])
        let hidden = view.binaryEdges(of: 2)
        #expect(hidden.left == nil && hidden.right == nil)
        #expect(expanded.isEmpty)
        #expect(view.traverse(from: 1, using: .dfs(order: .inorder)).vertices == [1, 6, 3, 7])
        #expect(expanded == [1, 3, 6, 7])
    }

    enum Position: CaseIterable, Sendable { case pair, left, right }

    @Test(arguments: Position.allCases)
    func filteredPositionsStopAtEachPredicate(_ position: Position) async {
        let expected = position == .pair ? [0, 1, 1, 2, 2] : (position == .left ? [0, 1, 1] : [0, 2, 2])
        for stop in 1 ... expected.count {
            await Task {
                var reads: [Int] = []
                func include(_ vertex: Int) -> Bool {
                    reads.append(vertex)
                    if reads.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }
                let completed = try? tree.withTaskCancellation { view in
                    let filtered = view.filtered(includeVertex: include, includeEdge: { include($0.destination) })
                    switch position {
                        case .pair:
                            let pair = filtered.binaryEdges(of: 0)
                            #expect(pair.left == nil && pair.right == nil)
                        case .left: #expect(filtered.leftEdge(of: 0) == nil)
                        case .right: #expect(filtered.rightEdge(of: 0) == nil)
                    }
                    return true
                }
                #expect(completed == nil)
                #expect(reads == Array(expected.prefix(stop)))
            }.value
        }
    }

    @Test func cancellationStopsBinaryPositionReads() async {
        let expanded = await Task {
            var expanded: [Int] = []
            let tree = LazyBinaryTree(root: 0) { vertex in
                expanded.append(vertex)
                withUnsafeCurrentTask { $0?.cancel() }
                return (vertex * 2 + 1, vertex * 2 + 2)
            }
            do {
                try tree.withTaskCancellation { view in
                    let pair = view.binaryEdges(of: 0)
                    #expect(pair.left == nil && pair.right == nil)
                    #expect(view.leftEdge(of: 1) == nil)
                    #expect(view.rightEdge(of: 1) == nil)
                    #expect(view.binaryEdges(of: 2).right == nil)
                }
                Issue.record("Expected CancellationError")
            } catch is CancellationError {
                #expect(tree.leftNeighbor(of: 3) == 7)
            } catch {
                Issue.record(error)
            }
            return expanded
        }.value
        #expect(expanded == [0, 3])
    }
}
