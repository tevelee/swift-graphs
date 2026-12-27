import Graphs
import Testing

struct LazyNeighborTests {
    private func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> G.AdjacentVertices {
        graph.adjacentVertices(of: vertex)
    }

    @Test func aPrefixReadsOnlyTheRequestedSteps() {
        var requests: [Int] = []
        var pulls = 0
        let graph = LazyIncidenceGraph(neighbors: { (vertex: Int) in
            requests.append(vertex)
            return [vertex, 2, 2, 3].lazy.map { neighbor in
                pulls += 1
                return neighbor
            }
        })
        let row = neighbors(graph, of: 1)
        #expect(requests == [1] && pulls == 0)
        #expect(Array(row.prefix(3)) == [1, 2, 2])
        #expect(pulls == 3)
        let listed = graph.withVertices(1 ... 3)
        #expect(Array(neighbors(listed, of: 1).prefix(1)) == [1])
        #expect(requests == [1, 1] && pulls == 4)
    }

    @Test func anEdgeProviderKeepsOptionalDestinations() {
        let graph = LazyIncidenceGraph(edges: { (vertex: Int?) in
            AnyIterator([nil, 2, 2].map { SimpleEdge(source: vertex, destination: $0) }.makeIterator())
        })
        #expect(Array(neighbors(graph, of: 1)) == [nil, 2, 2])
    }

    @Test func treeNeighborsFollowChildOrder() {
        var pulls = 0
        let tree = LazyTree(root: 0) { parent in
            [parent * 2 + 1, parent * 2 + 2].lazy.map { child in
                pulls += 1
                return child
            }
        }
        #expect(Array(neighbors(tree, of: 0).prefix(1)) == [1])
        #expect(pulls == 1)

        var requests: [Int] = []
        let binary = LazyBinaryTree(root: 0) { parent in
            requests.append(parent)
            switch parent {
                case 0: return (1, 2)
                case 1: return (nil, 3)
                default: return (nil, nil)
            }
        }
        #expect(Array(neighbors(binary, of: 0)) == [1, 2])
        #expect(Array(neighbors(binary, of: 1)) == [3])
        #expect(requests == [0, 1])
    }
}
