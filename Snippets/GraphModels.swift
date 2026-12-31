// snippet.hide
#if compiler(<6.2) || (GraphFamilies && Generation && Tours && Isomorphism && DerivedGraphs && Optimization && Planarity && Serialization)
    // snippet.show
    import Graphs

    // Graph families
    let complete = CompleteGraph(vertexCount: 5)
    let utilities = CompleteGraph(leftCount: 3, rightCount: 3)
    let line = PathGraph(vertexCount: 3)
    let ring = CycleGraph(vertexCount: 6)
    let star = StarGraph(leafCount: 4)
    let wheel = WheelGraph(spokeCount: 5)
    let ladder = LadderGraph(rungCount: 4)
    let cube = HypercubeGraph(dimension: 3)
    let petersen = PetersenGraph()
    print(utilities.vertexCount, utilities.edgeCount, utilities.isPlanar())  // 6 9 false

    // Matching across two partitions
    let shifts = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
    let staffed = shifts.maximumMatching(using: .hopcroftKarp())
    print(staffed.matchingSize)  // 3

    // Lazy graph products
    let products = line.products(with: line)
    let grid = products.cartesian()
    let diagonal = products.tensor()
    let both = products.strong()
    let blocks = products.lexicographic()

    let start = Pair(0, 0)
    let goal = Pair(2, 2)
    if let walk = grid.shortestPath(from: start, to: goal),
        let shortcut = both.shortestPath(from: start, to: goal)
    {
        print(walk.edges.count, shortcut.edges.count)  // 4 2
    }

    // Visit every edge or every vertex
    let trail = ring.eulerian.path(using: .hierholzer())
    let circuit = ring.eulerian.cycle(using: .hierholzer())
    let tour = ring.hamiltonian.path(from: 0, to: 5, using: .backtracking())
    let loop = ring.hamiltonian.cycle(using: .heuristic())
    print(ring.eulerian.hasPath(), ring.eulerian.hasCycle())  // true true

    // Compare graphs with different vertex labels
    let abc = InlineGraph(edges: [("A", "B"), ("B", "C")])
    let xyz = InlineGraph(edges: [("X", "Y"), ("Y", "Z")])
    print(abc.isIsomorphic(to: xyz, using: .vf2()))  // true
    let mapping = abc.findIsomorphism(to: xyz, using: .weisfeilerLehman())
    if let middle = mapping?["B"] { print(middle) }  // Y

    // Random networks
    let random = AdjacencyList.randomGraph(vertexCount: 50, using: .erdosRenyi(edgeProbability: 0.1))
    let scaleFree = AdjacencyList.randomGraph(vertexCount: 50, using: .barabasiAlbert(edgesPerVertex: 3))
    let smallWorld = AdjacencyList.randomGraph(
        vertexCount: 50,
        using: .wattsStrogatz(averageDegree: 4, rewiringProbability: 0.1)
    )

    // Custom properties
    enum City: VertexProperty, SerializableProperty { static let defaultValue = "" }
    enum Miles: EdgeProperty, SerializableProperty { static let defaultValue: UInt = 0 }

    var cities = AdjacencyList()
    let sf = cities.addVertex { $0[City.self] = "San Francisco" }
    let la = cities.addVertex { $0[City.self] = "Los Angeles" }
    cities.addEdge(from: sf, to: la) { $0[Miles.self] = 380 }
    print(cities[la][City.self])  // Los Angeles

    // Save and restore properties
    let formatter = GraphFormatter()
    let json = try formatter.string(
        from: cities,
        using: .json(),
        vertexProperties: [City.self],
        edgeProperties: [Miles.self]
    )
    var copy = AdjacencyList()
    try formatter.read(
        json,
        using: .json(),
        into: &copy,
        vertexProperties: [City.self],
        edgeProperties: [Miles.self]
    )
    print(copy.edges().map { copy[$0][Miles.self] })  // [380]

    // snippet.hide
    precondition(utilities.vertexCount == 6 && utilities.edgeCount == 9 && !utilities.isPlanar())
    precondition(staffed.matchingSize == 3)
    precondition(grid.shortestPath(from: start, to: goal)?.edges.count == 4)
    precondition(both.shortestPath(from: start, to: goal)?.edges.count == 2)
    precondition(ring.eulerian.hasPath() && ring.eulerian.hasCycle() && circuit?.edges.count == 6)
    precondition(tour?.vertices.count == 6 && mapping?["B"] == "Y" && abc.isIsomorphic(to: xyz, using: .vf2()))
    precondition(copy.edges().map { copy[$0][Miles.self] } == [380])
    precondition(copy.vertices().map { copy[$0][City.self] }.sorted() == ["Los Angeles", "San Francisco"])
#else
    print("Run swift run --traits Full GraphModels")
#endif
