// snippet.hide
#if compiler(<6.2) || (Pathfinding && Connectivity && Optimization && Analysis && Advanced)
    // snippet.show
    import Graphs

    typealias Network = WeightedGraph<String, UInt>
    let roads = Network {
        ("SF", "LA", 380)
        ("SF", "Vegas", 570)
        ("LA", "San Diego", 120)
        ("LA", "Vegas", 270)
        ("San Diego", "Phoenix", 355)
        ("Vegas", "Phoenix", 300)
        ("Phoenix", "Denver", 600)
    }
    let miles = CostDefinition<Network, UInt>.value

    // Traversal and lazy search
    let breadth = roads.traverse(from: "SF", using: .bfs())
    let depth = roads.traverse(from: "SF", using: .dfs(order: .postorder))
    let bestFirst = roads.traverse(from: "SF", using: .bestFirst(heuristic: .uniform(0)))
    let nearby = roads.traverse(from: "SF", using: .dfs().withinDepth(2, revisiting: .whenShallower))
    let deepening = roads.traverse(from: "SF", using: .iterativelyDeepeningDFS(maxDepth: 5))
    print(breadth.vertices)  // ["SF", "LA", "Vegas", "San Diego", "Phoenix", "Denver"]

    for visit in roads.search(from: "SF", using: .bfs()).prefix(3) {
        print(visit.currentVertex)  // SF, LA, Vegas
    }

    // Views and reachability
    let inbound = roads.reversed()
    let twoWay = roads.undirected()
    let open = roads.filterVertices { $0 != "Vegas" }
    let shortLegs = roads.filterEdges { roads[$0] <= 400 }
    print(inbound.reachableVertices(from: "Denver").count)  // 6
    print(twoWay.isConnected())  // true

    // Stop at the first available charger
    let chargers: Set = ["Vegas", "San Diego"]
    let chargingStop = roads.shortestPath(
        from: "SF",
        until: chargers.contains,
        using: .bfs().allowingTraversal { _, city in city != "Vegas" }
    )
    if let chargingStop {
        print(chargingStop.vertices)  // ["SF", "LA", "San Diego"]
    }

    // One destination
    let fewestStops = roads.shortestPath(from: "SF", to: "Denver")
    let shortest = roads.shortestPath(from: "SF", to: "Denver", weight: miles)
    let distance = roads.shortestDistance(from: "SF", to: "Denver", weight: miles)
    let bidirectional = roads.shortestPath(
        from: "SF",
        to: "Denver",
        using: .bidirectionalDijkstra(weight: miles)
    )
    let options = roads.kShortestPaths(from: "SF", to: "Denver", k: 3, using: .yen(weight: miles))

    for route in options {
        print(route.vertices.joined(separator: " → "), route.edges.reduce(0) { $0 + roads[$1] })
    }

    // Reuse a search or preprocess the network
    let fromSF = roads.shortestPaths(from: "SF", using: .dijkstra())
    let distances = roads.shortestDistances(from: "SF", using: .dijkstra())
    if let trip = fromSF.path(to: "Phoenix", in: roads) {
        print(trip.vertices)  // ["SF", "LA", "San Diego", "Phoenix"]
    }

    let index = roads.contractionHierarchy(weight: miles)
    let toDenver = index.shortestPath(from: "SF", to: "Denver")
    let toPhoenix = index.shortestPath(from: "LA", to: "Phoenix")

    // Signed costs and all-pairs queries
    let tolls = CostDefinition<Network, Int>.value { Int($0) - 150 }
    let cheapest = roads.shortestPath(from: "SF", to: "Denver", using: .bellmanFord(weight: tolls))
    let prices = roads.shortestPaths(from: "SF", using: .spfa(weight: tolls))
    let sparse = roads.shortestPathsForAllPairs(using: .johnson(weight: tolls))
    let dense = roads.shortestPathsForAllPairs(using: .floydWarshall(weight: tolls))
    print(sparse.hasPath(from: "Denver", to: "SF"))  // false

    // Components and points of failure
    let regions = roads.connectedComponents(using: .unionFind())
    let clusters = roads.connectedComponents(using: .dfs())
    let roundTrips = roads.stronglyConnectedComponents(using: .tarjan())
    let kosaraju = roads.stronglyConnectedComponents(using: .kosaraju())
    let critical = twoWay.articulationPoints(using: .tarjan())
    print(regions.componentCount, roundTrips.componentCount)  // 1 6
    print(critical.cutVertices.sorted(), critical.bridges.count)  // ["Phoenix"] 1

    // Structure and dependencies
    print(roads.isCyclic(), roads.isTree(), roads.isBipartite())  // false false false
    let order = roads.topologicalSort(using: .kahn())
    let postorder = roads.topologicalSort(using: .dfs())
    let batches = roads.topologicalGenerations()
    let reduced = roads.transitiveReduction()
    let condensed = roads.condensation()
    let longest = roads.longestPath(from: "SF", to: "Denver", weight: miles)
    if let count = roads.pathCount(from: "SF", to: "Denver") { print(count) }  // 3

    // Spanning trees and global minimum cut
    let tree = roads.minimumSpanningTree(using: .kruskal(weight: miles))!
    let prim = roads.minimumSpanningTree(using: .prim(weight: miles))!
    let boruvka = roads.minimumSpanningTree(using: .boruvka(weight: miles))!
    let cut = roads.minimumCut(using: .stoerWagner(weight: .unit))
    if let weight = tree.totalWeight { print(tree.edgeCount, weight) }  // 5 1670
    if let cut { print(cut.cutWeight) }  // 1

    // Flow and shipping costs
    let capacity = CostDefinition<Network, Int>.uniform(10)
    let trucks = roads.maximumFlow(from: "SF", to: "Denver", using: .dinic(capacity: capacity))
    let edmondsKarp = roads.maximumFlow(from: "SF", to: "Denver", capacity: capacity)
    let fordFulkerson = roads.maximumFlow(
        from: "SF",
        to: "Denver",
        using: .fordFulkerson(capacity: capacity)
    )
    let bottleneck = trucks.minimumCut
    let saturated = trucks.saturatedEdges(in: roads)
    let residual = trucks.residualGraph(in: roads)
    print(trucks.flowValue, bottleneck.cutEdges.count)  // 10 1

    let shipment = roads.minimumCostFlow(
        from: "SF",
        to: "Denver",
        capacity: capacity,
        unitCost: .value { Int($0) },
        demand: 4
    )
    print(shipment.flowValue, shipment.totalCost)  // 4 5820

    // Coloring, cliques and communities
    let colors = roads.coloring(using: .dsatur())
    let greedy = roads.coloring(using: .greedy())
    let welshPowell = roads.coloring(using: .welshPowell())
    let groups = twoWay.cliques(using: .bronKerbosch())
    let communities = twoWay.communities(using: .louvain())
    print(colors.colorCount, colors.isProper)  // 3 true
    print(groups.maximumCliqueSize)  // 3

    // Centrality
    let degree = roads.centrality(using: .degree())
    let rank = roads.centrality(using: .pageRank(dampingFactor: 0.85))
    let through = roads.centrality(using: .betweenness())
    let closeness = roads.centrality(using: .closeness())
    let influence = twoWay.centrality(using: .eigenvector())
    if let hub = through.mostCentralVertex() { print(hub) }  // Phoenix

    // Which cities can reach every other city in at most two legs?
    let reach = twoWay.distanceMetrics.eccentricities(using: .bfs())
    print(reach.center.sorted())  // ["Phoenix", "San Diego", "Vegas"]

    // snippet.hide
    precondition(nearby.vertices == ["SF", "LA", "San Diego", "Vegas", "Phoenix"])
    precondition(breadth.vertices == ["SF", "LA", "Vegas", "San Diego", "Phoenix", "Denver"])
    precondition(inbound.reachableVertices(from: "Denver").count == 6 && twoWay.isConnected())
    precondition(open.vertexCount == 5 && shortLegs.edgeCount == 5)
    precondition(chargingStop?.vertices == ["SF", "LA", "San Diego"])
    precondition(fewestStops?.vertices == ["SF", "Vegas", "Phoenix", "Denver"])
    precondition(distance == 1455 && shortest?.vertices == bidirectional?.vertices)
    precondition(options.map { path in path.edges.reduce(0) { $0 + roads[$1] } } == [1455, 1470, 1550])
    precondition(fromSF.path(to: "Phoenix", in: roads)?.vertices == ["SF", "LA", "San Diego", "Phoenix"])
    precondition(toDenver?.vertices == shortest?.vertices && toPhoenix?.vertices == ["LA", "San Diego", "Phoenix"])
    precondition(sparse.distance(from: "SF", to: "Denver") == .finite(855))
    precondition(sparse.distances == dense.distances && !sparse.hasPath(from: "Denver", to: "SF"))
    precondition(regions.componentCount == 1 && roundTrips.componentCount == 6)
    precondition(critical.cutVertices == ["Phoenix"] && critical.bridges.count == 1)
    precondition(!roads.isCyclic() && !roads.isTree() && !roads.isBipartite())
    precondition(roads.pathCount(from: "SF", to: "Denver") == 3 && longest?.vertices == options.last?.vertices)
    precondition(tree.edgeCount == 5 && tree.totalWeight == 1670 && cut?.cutWeight == 1)
    precondition(prim.totalWeight == tree.totalWeight && boruvka.totalWeight == tree.totalWeight)
    precondition(trucks.flowValue == 10 && bottleneck.cutEdges.count == 1)
    precondition(bottleneck.cutWeight == 10 && bottleneck.partitionA.contains("SF"))
    precondition(bottleneck.cutEdges.allSatisfy(saturated.contains))
    precondition(residual.edges(from: "Denver", to: "Phoenix").contains { residual[$0].isReverse && residual[$0].capacity == 10 })
    precondition(edmondsKarp.flowValue == trucks.flowValue && fordFulkerson.flowValue == trucks.flowValue)
    precondition(shipment.flowValue == 4 && shipment.totalCost == 5820)
    precondition(colors.isProper && colors.colorCount == 3 && groups.maximumCliqueSize == 3)
    precondition(through.mostCentralVertex() == "Phoenix")
    precondition(reach.radius == .finite(2) && reach.diameter == .finite(3))
    precondition(reach.center == ["Phoenix", "San Diego", "Vegas"])
#else
    print("Run swift run --traits Full CityNetwork")
#endif
