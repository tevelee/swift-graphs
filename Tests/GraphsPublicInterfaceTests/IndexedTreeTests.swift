import Graphs
import Testing

struct IndexedTreeTests {
    @Test func oneTreeConstraintAcceptsBothIndexes() throws {
        func links<T: Tree & VertexListGraph>(_ tree: T) -> Int { tree.vertexCount - 1 }
        let roads = WeightedGraph<Int, Int> {
            (1, 0, 3)
            (1, 2, 4)
        }.undirected()
        let network: IndexedTree = try #require(roads.tree())
        let hierarchy: IndexedRootedTree = try #require(network.rooted(at: 2))
        #expect(links(network) == 2)
        #expect(links(hierarchy) == 2)
        #expect(hierarchy.root == 2)
        #expect(hierarchy.parent(of: 1) == 2)
    }

    @Test func eitherEndpointCanStartAPathOrBecomeTheRoot() throws {
        let graph = WeightedGraph<Int, Int> {
            (1, 0, 3)
            (2, 1, 5)
            (1, 3, 7)
        }.undirected()
        let tree = try #require(graph.tree())
        #expect(tree.treeCount == 1 && tree.edgeCount == 3)
        #expect(tree.distanceSums() == [0: 5, 1: 3, 2: 5, 3: 5])
        for (start, end) in [(0, 2), (2, 0), (3, 2), (3, 0)] {
            let path = try #require(tree.path(from: start, to: end))
            #expect(path.vertices == [start, 1, end])
            for step in path.steps {
                #expect(graph.source(of: step.edge) == step.source)
                #expect(graph.destination(of: step.edge) == step.destination)
                #expect(tree.edge(from: step.source, to: step.destination) == step.edge)
                #expect(tree.incomingEdges(of: step.destination).contains(step.edge))
            }
            let rooted = try #require(tree.rooted(at: start))
            #expect(rooted.parent(of: 1) == start && rooted.parent(of: end) == 1)
        }
        let path = try #require(tree.path(from: 2, to: 3))
        #expect(path.edges.map { tree[$0] } == [5, 7])
        #expect(tree.path(from: 1, to: 1)?.edges.isEmpty == true)
        #expect(tree.path(from: 8, to: 8) == nil)
        #expect(tree.path(from: 0, to: 8) == nil)
    }

    @Test func isolatesAndOtherComponentsStaySeparate() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4]) {
            (1, 0, 3)
            (2, 3, 4)
        }.undirected()
        #expect(graph.tree() == nil)
        let forest: IndexedForest = try #require(graph.forest())
        #expect(forest.treeCount == 3 && forest.vertexCount == 5)
        #expect(forest.distanceSums() == [0: 1, 1: 1, 2: 1, 3: 1, 4: 0])
        #expect(forest.path(from: 0, to: 2) == nil)
        let reverse = try #require(forest.edge(from: 0, to: 1))
        #expect(forest[reverse] == 3 && forest.destination(of: reverse) == 1)
        let trees = forest.trees
        #expect(trees.map(\.vertexCount) == [2, 2, 1])
        #expect(trees[0].outDegree(of: 2) == 0)
        #expect(trees[0].source(of: trees[1].edges().first!) == nil)
        #expect(trees[0].path(from: 1, to: 3) == nil)
        #expect(trees[2].distanceSums() == [4: 0])
        let empty = WeightedGraph<Int, Int> {}.undirected()
        #expect(empty.tree() == nil && empty.forest()?.trees.isEmpty == true)
    }

    @Test func rejectsAsymmetryCyclesAndParallelEdges() {
        let graph = WeightedGraph<Int, Int> { (0, 1, 1) }.undirected()
        let oneWay = graph.filterEdges { !$0.flipped }
        #expect(oneWay.tree() == nil && oneWay.forest() == nil)
        let parallel = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (0, 1, 2)
        }.undirected()
        #expect(parallel.forest() == nil)
        let loop = WeightedGraph<Int, Int> { (0, 0, 1) }.undirected()
        #expect(loop.tree() == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func spanningSelectionsUseExactlyTheirCoveredVertices() throws {
            let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4, 5]) {
                (1, 0, 4)
                (1, 0, 1)
                (1, 2, 2)
                (2, 0, 9)
                (4, 3, 3)
            }.undirected()
            let chosen = graph.minimumSpanningForest(weight: .value)
            let trees = try #require(chosen.forest()).trees
            #expect(trees.map(\.vertexCount) == [3, 2, 1])
            #expect(graph.minimumSpanningTree(weight: .value) == nil)
            let tree = try #require(graph.minimumSpanningTree(using: .prim(weight: .value).startingAt(2)))
            #expect(Set(tree.vertices()) == [0, 1, 2])
            let path = try #require(tree.path(from: 0, to: 2))
            #expect(path.edges.map { graph[$0] } == [1, 2])
            let isolate = graph.minimumSpanningTree(using: .prim(weight: .value).startingAt(5))
            #expect(isolate?.vertexCount == 1)
        }
    #endif
}
