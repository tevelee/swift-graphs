import Graphs
import Testing

struct LazySequenceRowsTests {
    @Test func viewsSupplyNeighborAndEdgeProvidersDirectly() {
        let roads = InlineGraph(edges: [(0, 1), (0, 2), (0, 1), (1, 2)])
        let neighbors = LazyIncidenceGraph(neighbors: roads.successors)
        #expect(Array(neighbors.successors(of: 0)) == [1, 2, 1])
        #expect(neighbors.outDegree(of: 0) == 3)
        let selected = roads.filterEdges { $0.destination == 2 }
        let edges = LazyIncidenceGraph(edges: selected.outgoingEdges).withVertices(0 ... 2)
        #expect(Array(edges.successors(of: 0)) == [2])
        #expect(edges.outDegree(of: 0) == 1)
        #expect(edges.outDegree(of: 2) == 0)
    }

    @Test func aLookupStopsBeforeTheRestOfTheStream() {
        var pulled: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) in
            sequence(first: source + 1) { $0 < 100 ? $0 + 1 : nil }.lazy.map { target in
                pulled.append(target)
                return target
            }
        }
        #expect(pulled.isEmpty)
        #expect(graph.edge(from: 0, to: 3)?.destination == 3)
        #expect(pulled == [1, 2, 3])
    }

    @Test func collectionDegreesNeverEvaluateTheElements() {
        var reads = 0
        let graph = LazyIncidenceGraph { (source: Int) in
            (source ..< 100).lazy.map { key in
                reads += 1
                return key
            }
        }
        #expect(graph.outDegree(of: 2) == 98)
        #expect(reads == 0)
    }

    @Test func materializationPullsEachStreamOnce() {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> AnySequence<Int> in
            opened.append(vertex)
            var cursor = [[1, 1], [1, 0, 2], []][vertex].makeIterator()
            return AnySequence { AnyIterator { cursor.next() } }
        }
        let copy = graph.materialize(from: 0)
        #expect(opened == [0, 1, 2])
        #expect(copy.vertexCount == 3)
        #expect(copy.edgeCount == 5)
        let vertices = Array(copy.vertices())
        #expect(Array(copy.successors(of: vertices[0])) == [vertices[1], vertices[1]])
        #expect(Array(copy.successors(of: vertices[1])) == [vertices[1], vertices[0], vertices[2]])
    }
}
