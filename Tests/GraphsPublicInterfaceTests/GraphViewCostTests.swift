import Graphs
import Testing

struct GraphViewCostTests {
    private enum DepartureFee: VertexProperty { static let defaultValue = 0 }

    @Test func parallelRoadsKeepTheirIndividualFareInEitherDirection() throws {
        var roads = AdjacencyList()
        let start = roads.addVertex()
        let end = roads.addVertex()
        let first = roads.addEdge(from: start, to: end)
        let second = roads.addEdge(from: start, to: end)
        let express = try #require(first)
        let local = try #require(second)
        let fare = CostDefinition<AdjacencyList, Int>.map([express: 9, local: 3], default: 0)

        let walk = roads.undirected()
        let walkFare = walk.costFromBase(fare)
        for stop in [start, end] {
            #expect(walk.outgoingEdges(of: stop).map { walkFare.costToExplore($0, walk) } == [9, 3])
        }

        let expressOnly = roads.filterEdges { $0 == express }
        let retainedFare = expressOnly.costFromBase(fare)
        let inbound = expressOnly.reversed()
        let inboundFare = inbound.costFromBase(retainedFare)
        #expect(inbound.outgoingEdges(of: end).map { inboundFare.costToExplore($0, inbound) } == [9])
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(walk.shortestDistances(from: end, using: .dijkstra(weight: .nonnegative(walkFare)))[start] == 3)
            #expect(inbound.shortestDistances(from: end, using: .dijkstra(weight: .nonnegative(inboundFare)))[start] == 9)
        #endif
    }

    @Test func directionalCostsUseTheStoredSourceOnTheGraphBeingEvaluated() throws {
        var roads = AdjacencyList()
        let start = roads.addVertex { $0[DepartureFee.self] = 4 }
        let end = roads.addVertex { $0[DepartureFee.self] = 8 }
        let added = roads.addEdge(from: start, to: end)
        let road = try #require(added)
        let departure = CostDefinition<AdjacencyList, Int> { edge, graph in
            graph.source(of: edge).map { graph[$0][DepartureFee.self] } ?? 0
        }

        let inboundFare = roads.reversed().costFromBase(departure)
        let walkFare = roads.undirected().costFromBase(departure)
        let filteredFare = roads.filterVertices { _ in true }.costFromBase(departure)
        roads[start][DepartureFee.self] = 11
        let inbound = roads.reversed()
        let walk = roads.undirected()
        let filtered = roads.filterVertices { _ in true }
        let returning = try #require(walk.outgoingEdges(of: end).first { $0.base == road })
        #expect(inbound.source(of: road) == end)
        #expect(inboundFare.costToExplore(road, inbound) == 11)
        #expect(walkFare.costToExplore(returning, walk) == 11)
        #expect(filteredFare.costToExplore(road, filtered) == 11)
    }
}

@Test func storedValuesFollowTheVisibleEdgeAcrossViews() throws {
    var roads = WeightedGraph<String, UInt> {
        ("A", "B", 9)
        ("A", "B", 3)
    }
    let express = try #require(roads.edges(from: "A", to: "B").first)
    let open = roads.filterEdges { $0 == express }
    let back = open.reversed().memoized().orderingOutgoingEdges { _, _ in false }
    let walk = open.undirected()
    #expect(back.costs(.value)[express] == 9)
    for vertex in ["A", "B"] {
        #expect(walk.outgoingEdges(of: vertex).map(walk.costs(.value)) == [9])
    }
    let known = try #require(open.bipartiteView())
    #expect(known.costs(.value)[express] == 9)
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        let route = back.shortestPath(from: "B", to: "A", weight: .value)
        #expect(route?.edges == [express])
        #expect(walk.shortestDistance(from: "B", to: "A", using: .dijkstra(weight: .value)) == 9)
    #endif
    roads[express] = 12
    #expect(roads.reversed().costs(.value)[express] == 12)
    #expect(back.costs(.value)[express] == 9)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func oneVisitPreservesTheChosenParallelEdgeAndItsCostAcrossViews() throws {
        let trains = WeightedGraph<String, UInt> {
            ("Center", "Junction", 15)
            ("Center", "Junction", 10)
            ("Junction", "Airport", 15)
            ("Center", "Airport", 45)
        }
        let inbound = trains.reversed().memoized()
        let visits = inbound.search(from: "Airport", using: .dijkstra(weight: .value).withinCost(25))
        let center = try #require(visits.first { $0.currentVertex == "Center" })
        let route = try #require(center.recordedPath(to: "Center", in: inbound))
        #expect(center.currentDistance() == 25)
        #expect(route.vertices == ["Airport", "Junction", "Center"])
        #expect(route.edges.last == trains.edges(from: "Center", to: "Junction").last)
    }
#endif

@Test func storedValueReadersProjectFieldsOnViews() throws {
    struct Trip { let minutes: Int }
    let trips = WeightedGraph<String, Trip> { ("A", "B", Trip(minutes: 7)) }
    let inbound = trips.reversed().filterVertices { _ in true }
    let edge = try #require(inbound.outgoingEdges(of: "B").first { _ in true })
    #expect(inbound.costs(.value(\.minutes))[edge] == 7)
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        #expect(inbound.shortestDistance(from: "B", to: "A", using: .dijkstra(weight: .nonnegative(.value(\.minutes)))) == 7)
    #endif
}

@Test func computedPropertiesAndStoredEdgeValuesRemainIndependent() throws {
    enum Fee: EdgeProperty, VertexProperty { static let defaultValue = 0 }
    let roads = WeightedGraph<String, UInt> { ("A", "B", 8) }
    let edge = try #require(roads.edge(from: "A", to: "B"))
    let view = roads.withVertexProperty(for: Fee.self) { _, _ in 2 }
        .withEdgeProperty(for: Fee.self) { _, _ in 3 }.reversed()
    let properties = view[edge]
    #expect(properties[Fee.self] == 3)
    #expect(view["A"][Fee.self] == 2)
    let fare = try view.withTaskCancellation { $0.costs(.value)[edge] }
    #expect(fare == 8)
}

extension GraphViewCostTests {
    private enum Delay: EdgeProperty { static let defaultValue = 0 }

    private struct ClientView: EdgeProjectingGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = KeyedEdge<Int>
        var base: WeightedGraph<Int, Int>
    }

    @Test func projectsLazilyAgainstTheCurrentBase() {
        var roads = WeightedGraph<Int, Int>()
        let edge = roads.addEdge(from: 1, to: 2, value: 5)
        var reads = 0
        let toll = CostDefinition<WeightedGraph<Int, Int>, Int> { descriptor, graph in
            reads += 1
            return graph[descriptor]
        }
        var view = ClientView(base: roads)
        let cost = view.costFromBase(toll)
        view.base[edge] = 8
        let annotated = roads.withEdgeProperty(for: Delay.self) { _, _ in 1 }
        let filtered = annotated.filterEdges { _ in true }
        let reversed = filtered.reversed()
        let projected = reversed.costFromBase(filtered.costFromBase(annotated.costFromBase(toll)))
        #expect(reads == 0)
        #expect(cost.costToExplore(edge, view) == 8)
        #expect(projected.costToExplore(edge, reversed) == 5)
        #expect(reads == 2)
    }
}

@Test func inferredEdgePropertiesAgreeWithTheConcreteView() throws {
    enum Minutes: EdgeProperty { static let defaultValue = 0 }

    func read<G: EdgePropertyGraph & EdgeValuedGraph>(_ graph: G, edge: G.EdgeDescriptor) -> (Int, Int)
    where G.Payload: EdgeProperties {
        let properties = graph[edge]
        let stored: G.Payload = graph[edge]
        return (properties[Minutes.self], stored[Minutes.self])
    }

    var schedule = EdgePropertyValues()
    schedule[Minutes.self] = 4
    let roads = WeightedGraph<Int, EdgePropertyValues> { (0, 1, schedule) }
    let arrival = roads.withEdgeProperty(for: Minutes.self) { _, _ in 5 }
    let edge = try #require(roads.edge(from: 0, to: 1))
    let properties = arrival[edge]
    #expect(properties[Minutes.self] == 5)
    let (current, scheduled) = read(arrival, edge: edge)
    #expect(current == 5)
    #expect(scheduled == 4)
}

@Test func matchingEdgeResultTypesKeepBothReadersAvailable() throws {
    enum Minutes: EdgeProperty { static let defaultValue = 0 }
    typealias Times = ComputedEdgeProperties<EdgePropertyValues, Minutes>

    func check<G: EdgePropertyGraph & EdgeValuedGraph>(_ graph: G, edge: G.EdgeDescriptor)
    where G.Payload == G.EdgeProperties {
        let properties = graph[edge]
        #expect(properties[Minutes.self] == 5)
        #expect(graph.edgeMap(of: Minutes.self)[edge] == 5)
        #expect(graph.costs(.value)[edge][Minutes.self] == 4)
    }

    let schedule = Times(base: EdgePropertyValues()) { 4 }
    let roads = WeightedGraph<Int, Times> { (0, 1, schedule) }
    let edge = try #require(roads.edge(from: 0, to: 1))
    check(roads.withEdgeProperty(for: Minutes.self) { _, _ in 5 }, edge: edge)
}
