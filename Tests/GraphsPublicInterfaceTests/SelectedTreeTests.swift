import Graphs
import Testing

struct SelectedTreeTests {
    private struct FirstHop<G: IncidenceGraph>: SearchTreeAlgorithm where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Equatable {
        typealias Graph = G
        typealias Event = G.EdgeDescriptor

        func search(from source: G.VertexDescriptor, in graph: G, observation: AlgorithmObservation<Event>?) -> [Event] {
            var reached: Set<G.VertexDescriptor> = [source]
            var chosen: [Event] = []
            for edge in graph.outgoingEdges(of: source) {
                guard let next = graph.destination(of: edge), reached.insert(next).inserted else { continue }
                chosen.append(edge)
                observation?.receive(edge)
            }
            return chosen
        }

        func searchTree(from source: G.VertexDescriptor, in graph: G, observation: AlgorithmObservation<Event>?) -> IndexedRootedTree<G>? {
            let edges = search(from: source, in: graph, observation: observation)
            return IndexedRootedTree(root: source, edges: edges, in: graph)
        }
    }

    @Test func aClientCanIndexItsOwnDiscoveriesWithoutListingVerticesOrReopeningRows() throws {
        var reads: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) in
            reads.append(vertex)
            return [vertex, vertex + 2, vertex + 1, vertex + 2]
        }
        var events: [Int] = []
        let tree = try #require(graph.searchTree(from: 4, using: FirstHop().observing { events.append($0.destination) }))
        #expect(events == [6, 5])
        #expect(Array(tree.vertices()) == [4, 6, 5])
        #expect(tree.parent(of: 5) == 4)
        #expect(reads == [4])
    }

    @Test func childEdgesMayPrecedeTheirParentAndKeepParallelDescriptors() throws {
        let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 5), (0, 1, 3), (0, 2, 1), (1, 3, 4), (3, 0, 1)])
        let rejected = try #require(graph.outgoingEdges(of: 0).first { graph[$0] == 5 })
        let chosen = try #require(graph.outgoingEdges(of: 0).first { graph[$0] == 3 })
        let sibling = try #require(graph.edge(from: 0, to: 2))
        let child = try #require(graph.edge(from: 1, to: 3))
        var edges = [child, chosen, sibling].makeIterator()
        let tree = try #require(IndexedRootedTree(root: 0, edges: AnyIterator { edges.next() }, in: graph))
        #expect(Array(tree.vertices()) == [0, 1, 3, 2])
        #expect(Array(tree.edges()) == [chosen, child, sibling])
        #expect(tree.source(of: rejected) == nil)
        #expect(tree[chosen] == 3)
        #expect(tree.subtree(rootedAt: 1)?.parent(of: 3) == 1)
        #expect(IndexedRootedTree(root: 0, edges: [chosen, rejected], in: graph) == nil)
    }

    @Test func onlyTheSelectedEdgesMustFormOneTree() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 1), (1, 0), (0, 2)])
        let a = try #require(graph.edge(from: 0, to: 1))
        let b = try #require(graph.edge(from: 1, to: 2))
        let c = try #require(graph.edge(from: 2, to: 1))
        let back = try #require(graph.edge(from: 1, to: 0))
        let other = try #require(graph.edge(from: 0, to: 2))
        #expect(IndexedRootedTree(root: 0, edges: [], in: graph)?.vertexCount == 1)
        for invalid in [[a, a], [b], [b, c], [a, back], [a, b, other]] {
            #expect(IndexedRootedTree(root: 0, edges: invalid, in: graph) == nil)
        }
        let filtered = graph.filterEdges { $0 != b }
        #expect(IndexedRootedTree(root: 0, edges: [a, b], in: filtered) == nil)
    }

    @Test func cancellationInTheInputDiscardsThePrefix() async {
        let task = Task {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            var reads = 0
            var discarded = false
            do {
                try graph.withTaskCancellation { view in
                    let input = graph.edges().lazy.map { edge in
                        reads += 1
                        if reads == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                        return edge
                    }
                    discarded = IndexedRootedTree(root: 0, edges: input, in: view) == nil
                }
            } catch is CancellationError {
                return discarded && reads == 2
            } catch {}
            return false
        }
        #expect(await task.value)
    }
}
