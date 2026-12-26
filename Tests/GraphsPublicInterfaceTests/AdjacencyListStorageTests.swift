import Graphs
import Testing

struct AdjacencyListStorageTests {
    private struct Stops: VertexStorage {
        var ids: Set<Int> = []
        var next = 0
        var vertexCount: Int { ids.count }
        func vertices() -> Set<Int> { ids }
        func contains(_ vertex: Int) -> Bool { ids.contains(vertex) }
        mutating func addVertex() -> Int {
            ids.insert(next)
            defer { next += 1 }
            return next
        }
        mutating func remove(vertex: Int) { ids.remove(vertex) }
    }

    private enum Name: VertexProperty { static let defaultValue = "" }
    private enum Minutes: EdgeProperty { static let defaultValue = 1 }

    @Test func pairedStoresInferPropertyMapsAndKeepExistingEdges() {
        var stops = Stops()
        let a = stops.addVertex()
        let b = stops.addVertex()
        var edges = OrderedEdgeStorage<Int>()
        let edge = edges.addEdge(from: a, to: b)
        var routes = StorageBackedAdjacencyList(vertexStorage: stops, edgeStorage: edges)
        routes[a][Name.self] = "Home"
        routes[edge][Minutes.self] = 4
        let saved: AdjacencyListWithStores<Stops, OrderedEdgeStorage<Int>> = routes
        #expect(saved[a][Name.self] == "Home")
        #expect(saved[b][Name.self].isEmpty)
        #expect(saved[edge][Minutes.self] == 4)
        #expect(saved.destination(of: edge) == b)
    }

    @Test func descriptorsKeepTheirEndpointsAsOthersComeAndGo() {
        var stops = OrderedVertexStorage()
        var roads = OrderedEdgeStorage<Int>()
        var kept: [OrderedVertexStorage.Vertex] = []
        var expected: [(edge: OrderedEdgeStorage<Int>.Edge, source: Int, destination: Int)] = []
        var removed: (vertices: [OrderedVertexStorage.Vertex], edges: [OrderedEdgeStorage<Int>.Edge]) = ([], [])

        func check() {
            #expect(kept.allSatisfy(stops.contains) && !removed.vertices.contains(where: stops.contains))
            #expect(expected.allSatisfy { roads.endpoints(of: $0.edge).map { [$0.source, $0.destination] } == [$0.source, $0.destination] })
            #expect(removed.edges.allSatisfy { roads.endpoints(of: $0) == nil })
        }

        // Remove nothing, then the last, first and middle entries, then everything.
        for position in [nil, 7, 0, 3] as [Int?] {
            for index in 0 ..< 8 {
                kept.append(stops.addVertex())
                expected.append((roads.addEdge(from: index, to: index * 2), index, index * 2))
                check()
            }
            guard let position else { continue }
            removed.vertices.append(kept.remove(at: position == 7 ? kept.count - 1 : position))
            stops.remove(vertex: removed.vertices.last!)
            removed.edges.append(expected.remove(at: position == 7 ? expected.count - 1 : position).edge)
            roads.remove(edge: removed.edges.last!)
            check()
        }
        for vertex in kept { stops.remove(vertex: vertex) }
        for entry in expected { roads.remove(edge: entry.edge) }
        removed.vertices += kept
        removed.edges += expected.map(\.edge)
        kept = []
        expected = []
        check()
    }

    @Test func listingsFindTheRemainingDescriptorsAfterRemovals() {
        var roads = AdjacencyList()
        let stops = (0 ..< 40).map { _ in roads.addVertex() }
        let all = stops.indices.compactMap { roads.addEdge(from: stops[$0], to: stops[($0 * 7) % 40]) }
        let before = (vertices: roads.vertices(), edges: roads.edges())

        func check<Element>(_ listed: UniqueElements<Element>, holds expected: [Element], outOf all: [Element]) {
            #expect(listed.elements == expected)
            #expect(all.map(listed.firstIndex(of:)) == all.map(expected.firstIndex(of:)))
            #expect(all.map(listed.contains) == all.map(expected.contains))
            // A list that was built from other elements is equal, whatever finds its elements.
            let rebuilt = UniqueElements(expected)
            #expect(listed == rebuilt && listed.hashValue == rebuilt.hashValue)
        }

        // Leave gaps at the start, at the end, next to each other and alone.
        for removed in [0, 1, 39, 20, 21, 22, 30, 5, 38] {
            roads.remove(edge: all[removed])
            check(roads.edges(), holds: all.filter { roads.source(of: $0) != nil }, outOf: all)
        }
        var remaining = stops
        for removed in [3, 39, 0, 1, 17, 18] {
            roads.remove(vertex: stops[removed])
            remaining.removeAll { $0 == stops[removed] }
            check(roads.vertices(), holds: remaining, outOf: stops)
            check(roads.edges(), holds: all.filter { roads.source(of: $0) != nil }, outOf: all)
        }
        check(before.vertices, holds: stops, outOf: stops)
        check(before.edges, holds: all, outOf: all)
    }

    @Test(arguments: [[], [4], [0, 1, 2], [9, 8, 7], [3, 3, 6, 3], Array(0 ..< 10)])
    func removingSeveralDescriptorsMatchesRemovingEachOne(positions: [Int]) {
        var stops = OrderedVertexStorage()
        var roads = OrderedEdgeStorage<Int>()
        // Remove some first, so that numbers and positions differ and the list contains absent descriptors.
        let early = (stops.addVertex(), roads.addEdge(from: 0, to: 0))
        let vertices = (0 ..< 10).map { _ in stops.addVertex() }
        let edges = (0 ..< 10).map { roads.addEdge(from: $0, to: -$0) }
        stops.remove(vertex: early.0)
        roads.remove(edge: early.1)

        var separate = (stops: stops, roads: roads)
        for position in positions {
            separate.stops.remove(vertex: vertices[position])
            separate.roads.remove(edge: edges[position])
        }
        stops.remove(vertices: positions.map { vertices[$0] } + [early.0])
        roads.remove(edges: positions.map { edges[$0] } + [early.1])
        #expect(stops.vertices() == separate.stops.vertices())
        #expect(roads.edges() == separate.roads.edges())
        for (index, edge) in edges.enumerated() {
            let expected = positions.contains(index) ? nil : [index, -index]
            #expect(roads.endpoints(of: edge).map { [$0.source, $0.destination] } == expected)
        }
        // New descriptors still follow all earlier ones.
        #expect(stops.addVertex() == stops.vertices().last)
        #expect(roads.addEdge(from: 1, to: 2) == roads.edges().last)
    }

    @Test func descriptorsFromALongerListAreUnknown() {
        var short = AdjacencyList()
        let a = short.addVertex()
        let edge = short.addEdge(from: a, to: a)!
        var long = short
        let b = long.addVertex()
        let later = long.addEdge(from: a, to: b)!
        #expect(short.source(of: edge) == a)
        #expect(short.source(of: later) == nil)
        #expect(short.addEdge(from: a, to: b) == nil)
        #expect(long.destination(of: later) == b)
    }

    @Test func factoriesInferBothDefaultAndCustomVertexTypes() {
        let ordered: AdjacencyList = .with(vertices: .ordered(), edges: .ordered().indexed())
        #expect(ordered.edgeCount == 0)
        var stops = Stops()
        let a = stops.addVertex()
        var routes = AdjacencyList.with(vertices: stops)
        let b: Int = routes.addVertex()
        routes.addEdge(from: a, to: b)
        #expect(routes.inDegree(of: b) == 1)
        var simple = AdjacencyList.with(vertices: stops, edges: .ordered())
        let c = simple.addVertex()
        simple.addEdge(from: a, to: c)
        #expect(simple.shortestPath(from: a, to: c)?.vertices == [a, c])
    }

    @Test func aNamedRouteUsesTheSelectedStoresDescriptors() throws {
        typealias Roads = AdjacencyList
        func route(in roads: Roads, from a: Roads.Vertex, to b: Roads.Vertex) -> PathIn<Roads>? {
            roads.shortestPath(from: a, to: b)
        }
        var roads = Roads()
        let home = roads.addVertex()
        let park = roads.addVertex()
        let insertion = roads.addEdge(from: home, to: park)
        let edge: Roads.Edge = try #require(insertion)
        #expect(route(in: roads, from: home, to: park)?.edges == [edge])
    }

    @Test func unqualifiedInitializersStillInferTheDefaultGraph() {
        let first = AdjacencyList()
        let second = AdjacencyListWithEdges()
        let third = StorageBackedAdjacencyList()
        let graphs: [AdjacencyList] = [first, second, third]
        #expect(graphs.allSatisfy { $0.vertexCount == 0 })
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func bipartiteFactoriesKeepPartitionsAndInferTheDefaultStore() {
            let inferred = StorageBackedBipartiteAdjacencyList()
            let defaultList: BipartiteAdjacencyList = inferred
            #expect(defaultList.vertexCount == 0)
            var graph = BipartiteAdjacencyList.with(edges: .ordered().indexed())
            let left = graph.addVertex(to: .left)
            let right = graph.addVertex(to: .right)
            let another = graph.addVertex(to: .left)
            let invalid = graph.addEdge(from: left, to: another)
            #expect(invalid == nil)
            graph.addEdge(from: left, to: right)
            #expect(graph.inDegree(of: right) == 1)
            graph.move(vertex: right, to: .left)
            #expect(graph.outDegree(of: left) == 0)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            @Test func indexedCoordinateListSupportsBipartitePaths() {
                typealias Market = BipartiteAdjacencyListWithEdges<IndexedEdgeStorage<COOEdgeStorage<AdjacencyList.Vertex>>>
                var graph: Market = BipartiteAdjacencyList.with(edges: .coo().indexed())
                let seller: Market.Vertex = graph.addVertex(to: .left)
                let buyer = graph.addVertex(to: .right)
                let edge: Market.Edge? = graph.addEdge(from: seller, to: buyer)
                let path: PathIn<Market>? = graph.shortestPath(from: seller, to: buyer)
                #expect(path?.edges.first == edge)
                #expect(path?.vertices == [seller, buyer])
            }
        #endif
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func factoriesComposeWithIndexesAndPreserveConcreteTypes() {
            let rows: AdjacencyList.CSR = AdjacencyList.with(edges: .csr())
            let slots: AdjacencyList.COO.Indexed = AdjacencyList.with(edges: .coo().indexed())
            #expect(rows.vertexCount == 0 && slots.vertexCount == 0)
            var graph = AdjacencyList.with(vertices: Stops(), edges: .csr().indexed())
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.inDegree(of: b) == 1)
            var tree = AdjacencyList.with(edges: .binary().indexed())
            let parent = tree.addVertex()
            let child = tree.addVertex()
            tree.setLeftNeighbor(of: parent, to: child)
            #expect(tree.leftNeighbor(of: parent) == child)
        }

        @Test func chainedFactoriesMatchAnExpectedIndexedType() {
            typealias Roads = AdjacencyList.CSR.Indexed
            func emptyRoads() -> Roads { AdjacencyList.with(vertices: .ordered(), edges: .csr().indexed()) }
            var roads = emptyRoads()
            let a = roads.addVertex()
            let b = roads.addVertex()
            roads.addEdge(from: a, to: b)
            #expect(roads.inDegree(of: b) == 1)
            let slots: AdjacencyListWithStores<Stops, IndexedEdgeStorage<COOEdgeStorage<Int>>> = AdjacencyList.with(vertices: Stops(), edges: .coo().indexed())
            let tree = AdjacencyList.Binary.Indexed(edgeStorage: .binary().indexed())
            #expect(slots.edgeCount == 0 && tree.edgeCount == 0)
        }

        @Test func namedStoresPreserveTheUnderlyingGraphTypes() {
            let rows: AdjacencyListWithEdges<CSREdgeStorage<AdjacencyList.VertexDescriptor>> = AdjacencyList.CSR()
            let slots: AdjacencyListWithEdges<COOEdgeStorage<AdjacencyList.VertexDescriptor>> = AdjacencyList.COO()
            #expect(rows.vertexCount == 0 && slots.edgeCount == 0)

            var graph = AdjacencyList.CSR.Indexed()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.shortestPath(from: a, to: b)?.vertices == [a, b])
            #expect(graph.inDegree(of: b) == 1)
            graph.remove(vertex: b)
            #expect(graph.outDegree(of: a) == 0)
        }

        @Test func indexedBinaryStoragePreservesChildPositions() {
            var tree = AdjacencyList.Binary.Indexed()
            let root = tree.addVertex()
            let leaf = tree.addVertex()
            tree.setRightNeighbor(of: root, to: leaf)
            #expect(tree.leftNeighbor(of: root) == nil)
            #expect(tree.rightNeighbor(of: root) == leaf)
        }
    #endif
}
