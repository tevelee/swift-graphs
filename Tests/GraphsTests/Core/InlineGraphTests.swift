import Testing

@testable import Graphs

struct InlineGraphTests {
    @Test func createsEmptyGraph() {
        let graph = InlineGraph<String, SimpleEdge<String>>()

        #expect(graph.vertexCount == 0)
        #expect(graph.edgeCount == 0)
    }

    @Test func createsEmptyGraphWithConvenienceInitializer() {
        let graph: InlineGraph<String, SimpleEdge<String>> = InlineGraph()

        #expect(graph.vertexCount == 0)
        #expect(graph.edgeCount == 0)
    }

    @Test func addsVerticesAndEdges() {
        var graph: InlineGraph<String, SimpleEdge<String>> = InlineGraph()

        graph.addVertex("A")
        graph.addVertex("B")
        graph.addVertex("C")

        #expect(graph.vertexCount == 3)

        graph.addEdge(from: "A", to: "B")
        graph.addEdge(from: "B", to: "C")
        graph.addEdge(from: "A", to: "C")

        #expect(graph.edgeCount == 3)
        #expect(graph.outDegree(of: "A") == 2)
        #expect(graph.outDegree(of: "B") == 1)
        #expect(graph.outDegree(of: "C") == 0)
    }

    @Test func initializesFromEdgePairs() {
        let graph = InlineGraph(edges: [
            ("A", "B"),
            ("B", "C"),
            ("C", "D"),
            ("A", "D"),
        ])

        #expect(graph.vertexCount == 4)
        #expect(graph.edgeCount == 4)
        #expect(graph.outDegree(of: "A") == 2)
    }

    @Test func allInsertionPathsPreserveRowsAndFirstAppearance() {
        let pairs = [(2, 1), (1, 2), (2, 2), (2, 1), (1, 3)]
        let edges = pairs.map { SimpleEdge(source: $0.0, destination: $0.1) }
        var incremental = InlineGraph<Int, SimpleEdge<Int>>()
        for edge in edges { incremental.addEdge(edge) }

        for graph in [InlineGraph(edges: pairs), InlineGraph(edges: edges), incremental] {
            #expect(Array(graph.vertices()) == [2, 1, 3])
            #expect(graph.outgoingEdges(of: 2) == [edges[0], edges[2], edges[3]])
            #expect(graph.outgoingEdges(of: 1) == [edges[1], edges[4]])
            #expect(graph.outgoingEdges(of: 3).isEmpty)
        }
    }

    @Test func bulkInsertionReadsEachEndpointOnce() {
        final class Link: EdgeProtocol {
            var reads = 0
            var source: Int {
                reads += 1
                return 1
            }
            var destination: Int {
                reads += 1
                return 2
            }
        }

        let link = Link()
        let graph = InlineGraph(edges: [link])
        #expect(link.reads == 2)
        #expect(Array(graph.vertices()) == [1, 2])
        #expect(graph.outgoingEdges(of: 1).first === link)
    }

    @Test func initializesFromSimpleEdges() {
        let edges = [
            SimpleEdge(source: 1, destination: 2),
            SimpleEdge(source: 2, destination: 3),
            SimpleEdge(source: 3, destination: 1),
        ]

        let graph = InlineGraph(edges: edges)

        #expect(graph.vertexCount == 3)
        #expect(graph.edgeCount == 3)
    }

    @Test func worksWithCustomEdgeType() {
        struct WeightedEdge: EdgeProtocol, Equatable {
            let source: Int
            let destination: Int
            let weight: Double
        }

        var graph = InlineGraph<Int, WeightedEdge>()

        graph.addEdge(WeightedEdge(source: 1, destination: 2, weight: 5.0))
        graph.addEdge(WeightedEdge(source: 2, destination: 3, weight: 3.5))
        graph.addEdge(WeightedEdge(source: 1, destination: 3, weight: 8.0))

        #expect(graph.vertexCount == 3)
        #expect(graph.edgeCount == 3)

        let edgesFrom1 = graph.outgoingEdges(of: 1)
        #expect(edgesFrom1.count == 2)
        #expect(edgesFrom1.allSatisfy { $0.source == 1 })
    }

    @Test func adjacentVerticesReturnsCorrectNeighbors() {
        var graph = InlineGraph<String, SimpleEdge<String>>()

        graph.addEdge(from: "A", to: "B")
        graph.addEdge(from: "A", to: "C")
        graph.addEdge(from: "A", to: "D")

        let neighbors = Array(graph.adjacentVertices(of: "A"))
        #expect(neighbors.count == 3)
        #expect(Set(neighbors) == Set(["B", "C", "D"]))
    }

    @Test func removesVertex() {
        var graph = InlineGraph<String, SimpleEdge<String>>()

        graph.addEdge(from: "A", to: "B")
        graph.addEdge(from: "B", to: "C")
        graph.addEdge(from: "A", to: "C")

        #expect(graph.vertexCount == 3)
        #expect(graph.edgeCount == 3)

        graph.remove(vertex: "B")

        #expect(graph.vertexCount == 2)
        // Should remove edge from A to B, and edge from B to C
        #expect(graph.edgeCount == 1)
        #expect(graph.outDegree(of: "A") == 1)
    }

    @Test func removesEdge() {
        var graph = InlineGraph<String, SimpleEdge<String>>()

        let edge1 = graph.addEdge(from: "A", to: "B")
        graph.addEdge(from: "A", to: "C")

        #expect(graph.edgeCount == 2)

        graph.remove(edge: edge1)

        #expect(graph.edgeCount == 1)
        #expect(graph.outDegree(of: "A") == 1)

        let remainingEdges = graph.outgoingEdges(of: "A")
        #expect(remainingEdges.first?.destination == "C")
    }

    @Test func handlesIsolatedVertices() {
        var graph = InlineGraph<String, SimpleEdge<String>>()

        graph.addVertex("Isolated")
        graph.addEdge(from: "A", to: "B")

        #expect(graph.vertexCount == 3)
        #expect(graph.edgeCount == 1)
        #expect(graph.outDegree(of: "Isolated") == 0)
    }

    @Test func sourceAndDestinationAccessors() {
        var graph = InlineGraph<String, SimpleEdge<String>>()

        let edge = graph.addEdge(from: "X", to: "Y")

        #expect(graph.source(of: edge) == "X")
        #expect(graph.destination(of: edge) == "Y")
    }

    @Test func edgesEnumerationIncludesAllEdges() {
        var graph = InlineGraph<Int, SimpleEdge<Int>>()

        graph.addEdge(from: 1, to: 2)
        graph.addEdge(from: 2, to: 3)
        graph.addEdge(from: 1, to: 3)
        graph.addEdge(from: 3, to: 1)

        let allEdges = graph.edges()
        #expect(allEdges.count == 4)

        let sources = Set(allEdges.map(\.source))
        #expect(sources == Set([1, 2, 3]))
    }

    @Test func verticesEnumerationIncludesAllVertices() {
        let graph = InlineGraph(edges: [
            (1, 2),
            (2, 3),
            (3, 4),
            (4, 1),
        ])

        let allVertices = Set(graph.vertices())
        #expect(allVertices == Set([1, 2, 3, 4]))
    }

    @Test func removalOnlyReadsNecessaryEndpoints() {
        final class Reads {
            var sources = 0
            var destinations = 0
        }

        struct Edge: EdgeProtocol, Equatable {
            let from: Int
            let to: Int
            let reads: Reads

            var source: Int {
                reads.sources += 1
                return from
            }

            var destination: Int {
                reads.destinations += 1
                return to
            }

            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.from == rhs.from && lhs.to == rhs.to
            }
        }

        let reads = Reads()
        let edges = (0 ..< 128).map { Edge(from: $0, to: $0 + 1, reads: reads) }
        var graph = InlineGraph(edges: edges)
        reads.destinations = 0
        graph.remove(vertex: -1)
        #expect(reads.destinations == 0)
        reads.sources = 0
        graph.remove(edge: edges[64])
        #expect(reads.sources == 1)
        #expect(graph.edgeCount == 127)
    }

    @Test func removingTheLastDescriptorKeepsBothVertices() {
        let edge = SimpleEdge(source: 1, destination: 2)
        var graph = InlineGraph(edges: [edge, edge, edge])
        graph.remove(edge: edge)
        graph.remove(edge: edge)
        graph.remove(edge: SimpleEdge(source: 3, destination: 1))
        #expect(Array(graph.vertices()) == [1, 2])
        #expect(graph.edgeCount == 0)
        #expect(graph.outgoingEdges(of: 1).capacity == 0)
    }

    @Test(arguments: [1, 512])
    func vertexRemovalReleasesEmptiedRows(multiplicity: Int) {
        let sources = 0 ..< 64
        let sink = sources.upperBound
        var graph = InlineGraph(vertices: sources) { _ in
            Array(repeating: sink, count: multiplicity)
        }
        let original = graph
        graph.remove(vertex: sink)

        #expect(Array(graph.vertices()) == Array(sources))
        #expect(graph.edgeCount == 0)
        #expect(sources.allSatisfy { graph.outgoingEdges(of: $0).capacity == 0 })
        #expect(original.edgeCount == sources.count * multiplicity)
        #expect(sources.allSatisfy { original.outDegree(of: $0) == multiplicity })
        graph.addEdge(from: 0, to: sink)
        #expect(Array(graph.adjacentVertices(of: 0)) == [sink])
    }

    @Test func removalPreservesSurvivorOrderAndSharedRows() {
        let rows = [[0, 1, 2, 1, 3], [3, 0, 3, 2], [3, 2], [3, 1]]
        var graph = InlineGraph(vertices: rows.indices) { rows[$0] }
        let original = graph

        graph.remove(edge: SimpleEdge(source: 0, destination: 1))
        graph.remove(vertex: 3)

        #expect(Array(graph.vertices()) == [0, 1, 2])
        #expect(Array(graph.adjacentVertices(of: 0)) == [0, 2])
        #expect(Array(graph.adjacentVertices(of: 1)) == [0, 2])
        #expect(Array(graph.adjacentVertices(of: 2)) == [2])
        #expect(graph.edgeCount == 5)
        for source in rows.indices {
            #expect(Array(original.adjacentVertices(of: source)) == rows[source])
        }
    }
}
