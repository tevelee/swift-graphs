import Graphs
import Testing

struct TreePathTests {
    private struct Step: Equatable { let number: Int }

    // An implicit tree with no vertex list or hashing requirement.
    private struct Chain: RootedTree, BidirectionalGraph {
        typealias VertexDescriptor = Step
        typealias EdgeDescriptor = Int
        let root = Step(number: 0)
        let read: (Int) -> Void
        func incomingEdges(of vertex: Step) -> [Int] {
            read(vertex.number)
            return vertex == root ? [] : [vertex.number]
        }
        func inDegree(of vertex: Step) -> Int { vertex == root ? 0 : 1 }
        func outgoingEdges(of vertex: Step) -> [Int] { [vertex.number + 1] }
        func outDegree(of vertex: Step) -> Int { 1 }
        func source(of edge: Int) -> Step? { Step(number: edge - 1) }
        func destination(of edge: Int) -> Step? { Step(number: edge) }
    }

    @Test func valuesRestartAtEachRootAndAncestorsStopThere() {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
        let forest = tree.filterEdges { $0.destination != 2 && $0.destination != 7 }
        let depths = forest.pathValues(initial: 0) { count, _ in count + 1 }
        #expect(depths == [1: 0, 2: 0, 3: 1, 4: 1, 5: 1, 6: 2, 7: 0])
        #expect(Array(forest.ancestors(of: 4)) == [2])
        #expect(forest.parentEdge(of: 2) == nil)
        let labels: [Int: Int?] = forest.pathValues(initial: nil) { _, _ in nil }
        #expect(labels.count == 7)
        #expect(tree.filterVertices { _ in false }.pathValues(initial: 1) { value, _ in value }.isEmpty)
    }

    @Test func walkingUpNeedsOnlyIncomingRows() {
        var reads: [Int] = []
        let chain = Chain { reads.append($0) }
        let ancestors = chain.ancestors(of: Step(number: 1000))
        #expect(reads.isEmpty)
        #expect(ancestors.prefix(2).map(\.number) == [999, 998])
        #expect(reads == [1000, 999])
        #expect(chain.path(to: Step(number: 3))?.edges == [1, 2, 3])
        #expect(chain.parentEdge(of: chain.root) == nil)
    }

    @Test func aBranchStartsNewPathsAndStopsUpwardWalks() throws {
        let binary = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }
        let tree = binary.indexed(throughDepth: 3)
        let branch = try #require(tree.subtree(rootedAt: 3))
        #expect(tree.path(to: 14)?.vertices == [1, 3, 7, 14])
        #expect(branch.path(to: 14)?.vertices == [3, 7, 14])
        #expect(branch.path(to: 3)?.edges.isEmpty == true)
        #expect(branch.path(to: 1) == nil)
        #expect(branch.path(to: 8) == nil)
        #expect(Array(branch.ancestors(of: 14)) == [7, 3])
        #expect(Array(branch.ancestors(of: 3)).isEmpty)
        #expect(Array(branch.ancestors(of: 8)).isEmpty)
        #expect(branch.pathValues(initial: 0) { count, _ in count + 1 }[14] == 2)
    }

    @Test func pathsRetainSelectedEdgesAndTheirValues() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 5)
            (0, 1, 2)
            (1, 2, -3)
            (0, 3, 8)
        }
        let tree = try #require(graph.searchTree(from: 0, using: .bfs()))
        let path = try #require(tree.path(to: 2))
        #expect(path.source == 0 && path.destination == 2)
        #expect(path.edges.map { graph[$0] } == [5, -3])
        let totals = tree.pathValues(initial: 0) { $0 + tree[$1] }
        #expect(totals == [0: 0, 1: 5, 2: 2, 3: 8])
    }

    @Test func pathValuesKeepNilAndPropagateErrors() {
        enum Stop: Error { case requested }
        let tree = LazyTree(root: 1) { [$0 + 1] }.indexed(throughDepth: 2)
        let labels: [Int: Int?] = tree.pathValues(initial: nil) { parent, edge in
            parent == nil ? edge.destination : nil
        }
        #expect(labels.count == 3 && labels[2] == 2)
        #expect(throws: Stop.self) {
            try tree.pathValues(initial: 1) { _, _ in throw Stop.requested }
        }
    }
}
