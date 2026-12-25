import Graphs
import Testing

struct UniqueElementsTests {
    @Test func keepsTheFirstOccurrenceInOrder() {
        let cities = UniqueElements(["Rome", "Oslo", "Rome", "Lima"])
        #expect(Array(cities) == ["Rome", "Oslo", "Lima"])
        #expect(cities.count == 3)
        #expect(cities == ["Rome", "Oslo", "Lima"])
        #expect(cities != ["Oslo", "Rome", "Lima"])
        #expect(cities.elements == ["Rome", "Oslo", "Lima"])
        #expect(cities.description == #"["Rome", "Oslo", "Lima"]"#)
    }

    @Test func findsElementsByValue() {
        let cities: UniqueElements = ["Rome", "Oslo", "Lima"]
        #expect(cities.contains("Oslo"))
        #expect(!cities.contains("Paris"))
        #expect(cities.firstIndex(of: "Lima") == 2)
        #expect(cities.lastIndex(of: "Lima") == 2)
        #expect(!cities.contains("Paris") && cities.firstIndex(of: "Rome") == 0)
        #expect(cities.reversed() == ["Lima", "Oslo", "Rome"])
        #expect(Array(cities[1...]) == ["Oslo", "Lima"])
        #expect(cities.withContiguousStorageIfAvailable { $0.count } == 3)
    }

    @Test func emptyCollection() {
        let none = UniqueElements<Int>([])
        #expect(none.isEmpty && none.first == nil && !none.contains(0))
    }

    @Test func resultsOutliveChangesToTheGraph() throws {
        var graph = AdjacencyMatrix()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let added = graph.addEdge(from: a, to: b)
        let edge = try #require(added)
        let vertices = graph.vertices()
        let edges = graph.edges()
        graph.remove(vertex: a)
        #expect(Array(vertices) == [a, b])
        #expect(Array(edges) == [edge])
        #expect(Array(graph.vertices()) == [b])
        #expect(graph.edges().isEmpty)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func compressedRowsAreCollections() {
            var store = CSREdgeStorage<String>()
            let first = store.addEdge(from: "A", to: "B")
            _ = store.addEdge(from: "B", to: "C")
            let last = store.addEdge(from: "A", to: "C")

            // The second row starts partway through the stored block. Its positions still start at zero.
            let row = store.outgoingEdges(of: "B")
            #expect(row.startIndex == 0 && row.endIndex == 1)
            #expect(store.endpoints(of: row[0])?.destination == "C")

            let roads = store.outgoingEdges(of: "A")
            store.remove(edge: first)
            #expect(Array(roads) == [first, last])
            #expect(roads == [first, last])
            #expect(roads.withContiguousStorageIfAvailable { $0.count } == 2)
            #expect(Array(store.outgoingEdges(of: "A")) == [last])
            #expect(store.outgoingEdges(of: "Z").isEmpty)
        }
    #endif
}
