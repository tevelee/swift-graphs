import Graphs
import Testing

/// Accepts any graph that offers a capability by naming its vertices and edges in the parameter's type.
struct GraphProtocolSignatureTests {
    private typealias Roads = WeightedGraph<Int, Int>
    private typealias Road = Roads.EdgeDescriptor
    private typealias List = AdjacencyList
    private typealias Place = List.VertexDescriptor
    private typealias Link = List.EdgeDescriptor

    private enum Name: VertexProperty { static let defaultValue = "" }
    private enum Length: EdgeProperty { static let defaultValue = 0 }

    private let roads = Roads(edges: [(0, 1, 5), (1, 2, 6)])

    @Test func readableGraphs() throws {
        func vertices(_ graph: some VertexListGraph<Int, Road>) -> [Int] { Array(graph.vertices()) }
        func edges(_ graph: some EdgeListGraph<Int, Road>) -> Int { graph.edgeCount }
        func arrivals(_ graph: some BidirectionalGraph<Int, Road>) -> Int { graph.inDegree(of: 2) }
        func neighbors(_ graph: some AdjacencyGraph<Int, Road>) -> [Int] { Array(graph.adjacentVertices(of: 1)) }
        func road(_ graph: some EdgeLookupGraph<Int, Road>) -> Road? { graph.edge(from: 0, to: 1) }
        #expect(vertices(roads) == [0, 1, 2])
        #expect(edges(roads) == 2)
        #expect(arrivals(roads) == 1)
        #expect(neighbors(roads).contains(2))
        #expect(road(roads) != nil)

        func roadCount(_ graph: some UndirectedIncidenceGraph<Int, UndirectedGraphView<Roads>.EdgeDescriptor>) -> Int {
            Set(graph.outgoingEdges(of: 1).map(graph.edgeIdentity)).count
        }
        func origins<Edge>(_ graph: some BipartiteGraph<Int, Edge>) -> Set<Int> { Set(graph.leftPartition()) }
        #expect(roadCount(roads.undirected()) == 2)
        #expect(origins(try #require(roads.bipartiteView())) == [0, 2])
    }

    @Test func edgeLabelsAcceptDifferentStoredValueTypes() throws {
        func label(_ road: Road, in graph: some EdgeValuedGraph<Int, Road>) -> String {
            String(describing: graph[road])
        }

        let first = try #require(roads.edge(from: 0, to: 1))
        #expect(label(first, in: roads.reversed()) == "5")

        let routes = WeightedGraph<Int, String>(edges: [(0, 1, "Express")])
        let express = try #require(routes.edge(from: 0, to: 1))
        #expect(label(express, in: routes) == "Express")
    }

    @Test func aGraphAndItsReverseShareAnEdgeDescriptor() throws {
        if #available(macOS 13, iOS 16, tvOS 16, watchOS 9, *) {
            let first = try #require(roads.edge(from: 0, to: 1))
            let views: [any EdgeValuedGraph<Int, Road>] = [roads, roads.reversed()]
            let values = views.map { $0[first] as? Int }
            #expect(values == [5, 5])
        }
    }

    @Test func aFactoryInfersBothDescriptorsFromTheGraphType() throws {
        func makeRoad<V, E, G: RandomGraphConstructible<V, E>>(_ type: G.Type) -> (graph: G, start: V, end: V, road: E?) {
            var graph = type.init()
            let start = graph.addVertex()
            let end = graph.addVertex()
            let road = graph.addEdge(from: start, to: end)
            return (graph, start, end, road)
        }

        let list = makeRoad(AdjacencyList.self)
        let matrix = makeRoad(AdjacencyMatrix.self)
        let listRoad = try #require(list.road)
        let matrixRoad = try #require(matrix.road)
        #expect(list.graph.edge(from: list.start, to: list.end) == listRoad)
        #expect(matrix.graph.edge(from: matrix.start, to: matrix.end) == matrixRoad)
    }

    @Test func mutableAndPropertyGraphs() throws {
        func addPlace(to graph: inout some VertexMutableGraph<Place, Link>) -> Place { graph.addVertex() }
        func connect(_ a: Place, _ b: Place, in graph: inout some EdgeMutableGraph<Place, Link>) -> Link? { graph.addEdge(from: a, to: b) }
        func grow(_ graph: inout some MutableGraph<Place, Link>) { graph.addVertex() }
        func rename(_ place: Place, in graph: inout some MutableVertexPropertyGraph<Place, Link>) { graph[place][Name.self] = "Home" }
        func price(_ link: Link, in graph: inout some MutableEdgePropertyGraph<Place, Link>) { graph[link][Length.self] = 3 }
        func reset(_ place: Place, in graph: inout some MutablePropertyGraph<Place, Link>) { graph[place][Name.self] = "" }
        func name(_ place: Place, in graph: some VertexPropertyGraph<Place, Link>) -> String { graph[place][Name.self] }
        func weight(_ link: Link, in graph: some EdgePropertyGraph<Place, Link>) -> Int { graph[link][Length.self] }
        func both(_ place: Place, _ link: Link, in graph: some PropertyGraph<Place, Link>) -> Bool {
            graph[place][Name.self] == "Home" && graph[link][Length.self] == 3
        }

        var graph = List()
        let a = addPlace(to: &graph)
        let b = addPlace(to: &graph)
        let link = try #require(connect(a, b, in: &graph))
        grow(&graph)
        rename(a, in: &graph)
        price(link, in: &graph)
        #expect(graph.vertexCount == 3)
        #expect(name(a, in: graph) == "Home" && weight(link, in: graph) == 3 && both(a, link, in: graph))
        reset(a, in: &graph)
        #expect(name(a, in: graph).isEmpty)
    }
}
