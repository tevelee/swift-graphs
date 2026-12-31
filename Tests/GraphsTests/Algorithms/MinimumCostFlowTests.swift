#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct MinimumCostFlowTests {

        // MARK: - Helpers

        typealias G = AdjacencyList

        /// Verifies flow conservation: at every non-source, non-sink vertex the sum of
        /// incoming flows equals the sum of outgoing flows.
        private func verifyFlowConservation(
            graph: G,
            result: MinimumCostFlowResult<G.VertexDescriptor, G.EdgeDescriptor, Double>,
            source: G.VertexDescriptor,
            sink: G.VertexDescriptor
        ) {
            for vertex in graph.vertices() where vertex != source && vertex != sink {
                let incoming = graph.incomingEdges(of: vertex)
                    .map { result.flow(through: $0) }
                    .reduce(0.0, +)
                let outgoing = graph.outgoingEdges(of: vertex)
                    .map { result.flow(through: $0) }
                    .reduce(0.0, +)
                #expect(abs(incoming - outgoing) < 1e-9, "Flow conservation violated at vertex \(vertex)")
            }
        }

        // MARK: - Basic correctness

        /// Rounding can make going back and forth between two vertices look cheaper than going there once.
        @Test func decimalCostsDoNotSendThePathInCircles() {
            let roads = WeightedGraph<String, Double>(
                vertices: ["Depot", "Hub", "Shop", "Customers"],
                edges: [("Depot", "Hub", 0.1), ("Hub", "Shop", 0), ("Hub", "Shop", 0.1), ("Shop", "Customers", 1.3)]
            )
            let lanes = CostDefinition<WeightedGraph<String, Double>, Double> { edge, graph in
                graph.source(of: edge) == "Hub" ? 1 : 2
            }

            let result = roads.minimumCostFlow(from: "Depot", to: "Customers", capacity: lanes, unitCost: .value)

            #expect(result.flowValue == 2)
            #expect(abs(result.totalCost - 2.9) < 1e-12)
        }

        /// Costs in tenths and thirds must give the same flow as the exact whole-number costs.
        @Test(arguments: [10.0, 3, 7])
        func fractionalCostsMatchWholeNumberCosts(denominator: Double) {
            for seed in 0 ..< 60 {
                func value(_ worker: Int, _ job: Int) -> Int { (seed * 31 + worker * 17 + job * 23 + worker * job * 7) % 29 }
                // Vertices 1...5 are workers and 6...10 are jobs.
                var edges = (1 ... 5).flatMap { worker in (6 ... 10).map { (worker, $0, value(worker, $0)) } }
                edges += (1 ... 5).map { (0, $0, value($0, $0)) } + (6 ... 10).map { ($0, 11, value($0, 0)) }
                let whole = WeightedGraph(vertices: Array(0 ... 11), edges: edges)
                let fractions = WeightedGraph(vertices: Array(0 ... 11), edges: edges.map { ($0.0, $0.1, Double($0.2) / denominator) })

                let exact = whole.minimumCostFlow(from: 0, to: 11, capacity: .uniform(1), unitCost: .value)
                let rounded = fractions.minimumCostFlow(from: 0, to: 11, capacity: .uniform(1), unitCost: .value)

                #expect(rounded.flowValue == Double(exact.flowValue))
                #expect(abs(rounded.totalCost * denominator - Double(exact.totalCost)) < 1e-9)
            }
        }

        @Test func minimumIntegerUnitCostCanBeSentAndRerouted() throws {
            var graph = AdjacencyList()
            let s = graph.addVertex()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let t = graph.addVertex()
            graph.addEdge(from: s, to: a)
            let cheapEdge = graph.addEdge(from: a, to: b)
            let cheap = try #require(cheapEdge)
            graph.addEdge(from: b, to: t)
            let alternateEdge = graph.addEdge(from: s, to: b)
            let alternate = try #require(alternateEdge)
            graph.addEdge(from: a, to: t)
            let price = CostDefinition<G, Int> { edge, _ in
                if edge == cheap { return .min }
                return edge == alternate ? -1 : 0
            }
            let first = graph.minimumCostFlow(from: s, to: t, capacity: .uniform(1), unitCost: price, demand: 1)
            #expect(first.totalCost == Int.min)
            #expect(first.flow(through: cheap) == 1)

            // The second path reaches b at -1 and returns to a at Int.max.
            let both = graph.minimumCostFlow(from: s, to: t, capacity: .uniform(1), unitCost: price)
            #expect(both.flowValue == 2)
            #expect(both.totalCost == -1)
            #expect(both.flow(through: cheap) == 0)
            #expect(both.flow(through: alternate) == 1)
        }

        private struct Arc {
            let from: String
            let to: String
            let capacity: Double
            let unitCost: Double
            let expectedFlow: Double
        }

        private func check(
            _ arcs: [Arc],
            sink: String = "t",
            demand: Double? = nil,
            flow: Double,
            cost: Double,
            feasible: Bool = true
        ) throws {
            var graph = G()
            var vertices: [String: G.VertexDescriptor] = [:]
            func vertex(_ label: String) -> G.VertexDescriptor {
                if let existing = vertices[label] { return existing }
                let added = graph.addVertex { $0.label = label }
                vertices[label] = added
                return added
            }

            let source = vertex("s")
            let target = vertex(sink)
            var edges: [G.EdgeDescriptor] = []
            for arc in arcs {
                let from = vertex(arc.from)
                let to = vertex(arc.to)
                let edge = graph.addEdge(from: from, to: to)
                let descriptor = try #require(edge)
                graph[descriptor].weight = arc.capacity
                graph[descriptor].unitCost = arc.unitCost
                edges.append(descriptor)
            }

            let result = graph.minimumCostFlow(
                from: source,
                to: target,
                capacity: .property(\.weight),
                unitCost: .property(\.unitCost),
                demand: demand
            )
            #expect(result.flowValue == flow)
            #expect(result.totalCost == cost)
            #expect(result.isFeasible == feasible)
            #expect(edges.map { result.flow(through: $0) } == arcs.map(\.expectedFlow))
            verifyFlowConservation(graph: graph, result: result, source: source, sink: target)
        }

        enum Network: CaseIterable {
            case singleEdge, parallelPaths, unmetDemand, noPath, zeroCapacity, sameTerminal
            case transportation, diamond, bottleneck, edgeLookup, unusedRoute, zeroDemand, exactCapacity, sharedExit
        }

        @Test(arguments: Network.allCases)
        func optimalFlow(_ network: Network) throws {
            switch network {
                case .singleEdge:
                    try check([Arc(from: "s", to: "t", capacity: 5, unitCost: 3, expectedFlow: 5)], flow: 5, cost: 15)
                case .parallelPaths:
                    try checkParallelPaths(cheap: 3, expensive: 3, cost: 24)
                case .unmetDemand:
                    try check([Arc(from: "s", to: "t", capacity: 5, unitCost: 1, expectedFlow: 5)], demand: 10, flow: 5, cost: 5, feasible: false)
                case .noPath:
                    try check([Arc(from: "s", to: "x", capacity: 5, unitCost: 1, expectedFlow: 0)], flow: 0, cost: 0)
                case .zeroCapacity:
                    try check([Arc(from: "s", to: "t", capacity: 0, unitCost: 1, expectedFlow: 0)], flow: 0, cost: 0)
                case .sameTerminal:
                    try check([Arc(from: "s", to: "s", capacity: 5, unitCost: 1, expectedFlow: 0)], sink: "s", flow: 0, cost: 0)
                case .transportation:
                    try check(
                        [
                            Arc(from: "s", to: "a", capacity: 4, unitCost: 2, expectedFlow: 4),
                            Arc(from: "s", to: "b", capacity: 3, unitCost: 3, expectedFlow: 3),
                            Arc(from: "a", to: "t", capacity: 4, unitCost: 1, expectedFlow: 4),
                            Arc(from: "b", to: "t", capacity: 5, unitCost: 2, expectedFlow: 3),
                        ],
                        flow: 7,
                        cost: 27
                    )
                case .diamond:
                    // Five units cross from a to b to use the cheaper entrance to the network.
                    try check(
                        [
                            Arc(from: "s", to: "a", capacity: 10, unitCost: 1, expectedFlow: 10),
                            Arc(from: "s", to: "b", capacity: 10, unitCost: 3, expectedFlow: 5),
                            Arc(from: "a", to: "t", capacity: 5, unitCost: 2, expectedFlow: 5),
                            Arc(from: "b", to: "t", capacity: 10, unitCost: 1, expectedFlow: 10),
                            Arc(from: "a", to: "b", capacity: 5, unitCost: 0, expectedFlow: 5),
                        ],
                        flow: 15,
                        cost: 45
                    )
                case .bottleneck:
                    // Both arcs entering the sink must be saturated, leaving the free cross edge unused.
                    try check(
                        [
                            Arc(from: "s", to: "a", capacity: 2, unitCost: 5, expectedFlow: 2),
                            Arc(from: "s", to: "b", capacity: 2, unitCost: 1, expectedFlow: 1),
                            Arc(from: "a", to: "t", capacity: 2, unitCost: 1, expectedFlow: 2),
                            Arc(from: "b", to: "t", capacity: 1, unitCost: 10, expectedFlow: 1),
                            Arc(from: "a", to: "b", capacity: 2, unitCost: 0, expectedFlow: 0),
                        ],
                        demand: 3,
                        flow: 3,
                        cost: 23
                    )
                case .edgeLookup:
                    try check([Arc(from: "s", to: "t", capacity: 7, unitCost: 2, expectedFlow: 7)], flow: 7, cost: 14)
                case .unusedRoute:
                    try checkParallelPaths(demand: 3, cheap: 3, expensive: 0, cost: 6, expensiveUnitCost: 100)
                case .zeroDemand:
                    try checkParallelPaths(demand: 0, cheap: 0, expensive: 0, cost: 0)
                case .sharedExit:
                    // The detour through b improves the first distance to a. The next search
                    // must reach a directly, then the saturated exit makes t unreachable.
                    try check(
                        [
                            Arc(from: "s", to: "a", capacity: 1, unitCost: 9, expectedFlow: 1),
                            Arc(from: "s", to: "b", capacity: 1, unitCost: 1, expectedFlow: 1),
                            Arc(from: "b", to: "a", capacity: 1, unitCost: 1, expectedFlow: 1),
                            Arc(from: "a", to: "t", capacity: 2, unitCost: 0, expectedFlow: 2),
                        ],
                        demand: 3,
                        flow: 2,
                        cost: 11,
                        feasible: false
                    )
                case .exactCapacity:
                    try checkParallelPaths(demand: 6, cheap: 3, expensive: 3, cost: 24)
            }
        }

        private func checkParallelPaths(
            demand: Double? = nil,
            cheap: Double,
            expensive: Double,
            cost: Double,
            expensiveUnitCost: Double = 3
        ) throws {
            try check(
                [
                    Arc(from: "s", to: "a", capacity: 3, unitCost: 1, expectedFlow: cheap),
                    Arc(from: "a", to: "t", capacity: 3, unitCost: 1, expectedFlow: cheap),
                    Arc(from: "s", to: "b", capacity: 3, unitCost: expensiveUnitCost, expectedFlow: expensive),
                    Arc(from: "b", to: "t", capacity: 3, unitCost: expensiveUnitCost, expectedFlow: expensive),
                ],
                demand: demand,
                flow: cheap + expensive,
                cost: cost
            )
        }

        @Test(arguments: [(0.5, 1.0), (3.0, 6.0), (4.5, 15.0)])
        func demandLessThanMaxFlow_stopsAtDemand(_ demand: Double, expectedCost: Double) throws {
            let cheap = min(demand, 3)
            try checkParallelPaths(demand: demand, cheap: cheap, expensive: demand - cheap, cost: expectedCost)
        }

        // MARK: - Observation

        @Test func repeatedIncidencesReportTheCombinedFlowOfTheirDescriptor() {
            let graph = LazyIncidenceGraph(neighbors: { (vertex: Int) in vertex == 0 ? [1, 1] : [] })
                .snapshot(reachableFrom: [0])
            typealias Algorithm = SuccessiveShortestPaths<IncidenceSnapshot<Int, SimpleEdge<Int>>, Int>
            var flows: [Int] = []
            let algorithm = Algorithm(capacity: .uniform(1), unitCost: .uniform(3))
                .observing(Algorithm.EventCases.flowUpdated) { flows.append($0.flow) }
            let result = graph.minimumCostFlow(from: 0, to: 1, demand: nil, using: algorithm)

            #expect(result.flowValue == 2)
            #expect(result.totalCost == 6)
            #expect(result.flow(through: SimpleEdge(source: 0, destination: 1)) == 2)
            #expect(flows == [1, 2])
        }

        @Test func reroutesAnEarlierAssignmentThroughABackwardArc() {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let sink = graph.addVertex()
            let alice = graph.addVertex()
            let bob = graph.addVertex()
            let firstJob = graph.addVertex()
            let secondJob = graph.addVertex()

            @discardableResult
            func connect(_ from: G.VertexDescriptor, _ to: G.VertexDescriptor, cost: Double = 0) -> G.EdgeDescriptor {
                let edge = graph.addEdge(from: from, to: to)!
                graph[edge].weight = 1
                graph[edge].unitCost = cost
                return edge
            }
            connect(source, alice)
            let toBob = connect(source, bob)
            let firstAssignment = connect(alice, firstJob, cost: 1)
            let aliceToSecond = connect(alice, secondJob, cost: 2)
            let bobToFirst = connect(bob, firstJob, cost: 2)
            let opposite = connect(firstJob, alice, cost: 10)
            connect(bob, secondJob, cost: 100)
            connect(firstJob, sink)
            let fromSecond = connect(secondJob, sink)

            typealias Algorithm = SuccessiveShortestPaths<G, Double>
            var paths: [[G.EdgeDescriptor?]] = []
            var assignmentFlows: [Double] = []
            let algorithm = Algorithm(capacity: .property(\.weight), unitCost: .property(\.unitCost))
                .observing(Algorithm.EventCases.pathAugmentationStarted) { paths.append($0.edges) }
                .observing(Algorithm.EventCases.flowUpdated) {
                    if $0.edge == firstAssignment { assignmentFlows.append($0.flow) }
                }
            let result = graph.minimumCostFlow(from: source, to: sink, demand: 2, using: algorithm)

            #expect(result.isFeasible)
            #expect(result.totalCost == 4)
            #expect(result.flow(through: firstAssignment) == 0)
            #expect(result.flow(through: opposite) == 0)
            #expect(assignmentFlows == [1, 0])
            #expect(paths.last == [toBob, bobToFirst, nil, aliceToSecond, fromSecond])
        }

        @Test func observationReceivesAllEvents() {
            // s→a→t, one augmenting path, demand satisfied in one iteration.
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let a = graph.addVertex { $0.label = "a" }
            let t = graph.addVertex { $0.label = "t" }
            graph.addEdge(from: s, to: a) {
                $0.weight = 4.0
                $0.unitCost = 1.0
            }
            graph.addEdge(from: a, to: t) {
                $0.weight = 4.0
                $0.unitCost = 2.0
            }

            var findPathCount = 0
            var augmentPathCount = 0
            var updateFlowCount = 0
            var iterationCount = 0

            typealias Cases = SuccessiveShortestPaths<AdjacencyList, Double>.EventCases
            let algorithm = SuccessiveShortestPaths<AdjacencyList, Double>(
                capacity: .property(\.weight),
                unitCost: .property(\.unitCost)
            )
            .observing(Cases.pathSearchStarted) { _ in findPathCount += 1 }
            .observing(Cases.pathAugmentationStarted) { _ in augmentPathCount += 1 }
            .observing(Cases.flowUpdated) { _ in updateFlowCount += 1 }
            .observing(Cases.iterationCompleted) { _ in iterationCount += 1 }

            _ = graph.minimumCostFlow(
                from: s,
                to: t,
                demand: nil,
                using: algorithm
            )

            #expect(findPathCount >= 1, "pathSearchStarted fires at least once per iteration")
            #expect(augmentPathCount >= 1, "pathAugmentationStarted fires when a path is found")
            #expect(updateFlowCount >= 1, "flowUpdated fires for each edge whose flow changes")
            #expect(iterationCount >= 1, "iterationCompleted fires after each augmentation")
        }

        @Test func composedObservationsBothReceiveEvents() {
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let t = graph.addVertex { $0.label = "t" }
            graph.addEdge(from: s, to: t) {
                $0.weight = 5.0
                $0.unitCost = 2.0
            }

            var count1 = 0
            var count2 = 0

            typealias Cases = SuccessiveShortestPaths<AdjacencyList, Double>.EventCases
            let algorithm = SuccessiveShortestPaths<AdjacencyList, Double>(
                capacity: .property(\.weight),
                unitCost: .property(\.unitCost)
            )
            .observing(Cases.iterationCompleted) { _ in count1 += 1 }
            .observing(Cases.iterationCompleted) { _ in count2 += 1 }

            _ = graph.minimumCostFlow(
                from: s,
                to: t,
                demand: nil,
                using: algorithm
            )

            #expect(count1 >= 1)
            #expect(count2 >= 1)
            #expect(count1 == count2, "Both composed observations must receive identical event counts")
        }

        @Test func iterationCompletedReportsRunningTotals() {
            // Two separate augmenting paths: s→a (cap=2, cost=1) and s→b (cap=3, cost=3)
            // both leading to t. SSP will augment in two iterations.
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let t = graph.addVertex { $0.label = "t" }
            let a = graph.addVertex { $0.label = "a" }
            let b = graph.addVertex { $0.label = "b" }

            graph.addEdge(from: s, to: a) {
                $0.weight = 2.0
                $0.unitCost = 1.0
            }
            graph.addEdge(from: a, to: t) {
                $0.weight = 2.0
                $0.unitCost = 0.0
            }
            graph.addEdge(from: s, to: b) {
                $0.weight = 3.0
                $0.unitCost = 3.0
            }
            graph.addEdge(from: b, to: t) {
                $0.weight = 3.0
                $0.unitCost = 0.0
            }

            var snapshots: [(Double, Double)] = []
            typealias Cases = SuccessiveShortestPaths<AdjacencyList, Double>.EventCases
            let algorithm = SuccessiveShortestPaths<AdjacencyList, Double>(
                capacity: .property(\.weight),
                unitCost: .property(\.unitCost)
            )
            .observing(Cases.iterationCompleted) { completion in
                snapshots.append((completion.totalFlow, completion.totalCost))
            }

            _ = graph.minimumCostFlow(
                from: s,
                to: t,
                demand: nil,
                using: algorithm
            )

            #expect(snapshots.map(\.0) == [2, 5])
            #expect(snapshots.map(\.1) == [2, 11])
        }

        // MARK: - Reduced costs
        /// The first shipment costs -32. Its large negative unit cost must not erase the difference
        /// between the remaining routes when the search shifts the cost at the sink.
        @Test func aLargePotentialDoesNotHideTheCheaperRoute() {
            let tiny = 0x1p-50
            let graph = WeightedGraph<String, Double>(edges: [
                ("s", "t", -0x1p55), ("s", "t", 2), ("s", "a", 1), ("a", "t", 0),
            ])
            let capacity = CostDefinition<WeightedGraph<String, Double>, Double> { edge, graph in
                graph[edge] < 0 ? tiny : 1
            }
            let result = graph.minimumCostFlow(from: "s", to: "t", capacity: capacity, unitCost: .value, demand: 1 + tiny)
            #expect(result.isFeasible)
            #expect(result.totalCost == -31)
        }

        /// No arc with residual capacity may cost less than the rise in potential along it. Otherwise a later search
        /// could miss the cheapest path. After the last search this also proves that the flow is optimal.
        @Test(arguments: 1 ... 6)
        func everyResidualArcKeepsANonnegativeReducedCost(seed: Int) throws {
            struct Lane { let capacity: Int, cost: Int }
            let count = 60
            // Shifting the costs by a height for each vertex adds negative costs but no negative cycle.
            func height(_ vertex: Int) -> Int { seed.isMultiple(of: 2) ? vertex * 37 % 23 : 0 }
            let graph = WeightedGraph<Int, Lane>(vertices: Array(0 ..< count)) {
                for i in 0 ..< 6 * count {
                    let from = i % count
                    let to = (from + 1 + (i * i + 7 * seed * i) % 59) % count
                    (from, to, Lane(capacity: 1 + i % 4, cost: i * i % 31 + height(from) - height(to)))
                }
            }
            var network = ResidualNetwork(graph: graph, source: 0, sink: 1, capacityCost: .init { edge, graph in graph[edge].capacity })
            let costs = network.originals.map { graph[$0].cost }
            var distances: [Int?] = Array(repeating: nil, count: count)
            distances[0] = 0
            for _ in 0 ..< count {
                for (edge, cost) in costs.enumerated() where network.capacity[2 * edge] > 0 {
                    let (from, to) = (network.destination[2 * edge + 1], network.destination[2 * edge])
                    if let distance = distances[from] { distances[to] = min(distances[to] ?? .max, distance + cost) }
                }
            }
            var search = ReducedCostSearch(costs: costs, vertexCount: count, distances: distances.map { $0.map { RelaxationDistance($0) } })
            var unitCosts: [Int] = []
            while let path = search.cheapestAugmentingPath(in: network) {
                unitCosts.append(path.unitCost.value)
                network.augment(path.arcs, by: path.bottleneck) { _, _, _ in }
                for arc in network.destination.indices where network.capacity[arc] > 0 {
                    let (from, to) = (network.destination[arc ^ 1], network.destination[arc])
                    guard distances[from] != nil else { continue }
                    let cost = arc.isMultiple(of: 2) ? costs[arc / 2] : -costs[arc / 2]
                    try #require(cost + search.potentials[from].value - search.potentials[to].value >= 0)
                }
            }
            #expect(unitCosts.count > 3)
            #expect(unitCosts == unitCosts.sorted())
        }

        @Test func inaccessiblePricesDoNotWidenTheSearch() {
            let graph = WeightedGraph<Int, Double>(edges: [
                (0, 1, 0.1), (1, 2, 0.2), (3, 1, 0x1p200), (0, 2, 0x1p300),
            ])
            let network = ResidualNetwork(
                graph: graph,
                source: 0,
                sink: 2,
                capacityCost: CostDefinition<WeightedGraph<Int, Double>, Double> { edge, graph in
                    graph[edge] == 0x1p300 ? 0 : 1
                }
            )
            let search = QueuedFlowSearch(costs: network.originals.map { graph[$0] }, in: network)
            guard case .units = search.scale else {
                Issue.record("Only the two fractional prices can occur on a route")
                return
            }
        }

        @Test func searchStopsAtTheSink() throws {
            // The sink is next to the source. A long way leads elsewhere.
            let detour = (3 ..< 100).map { ($0 - 1, $0, 1) }
            let graph = WeightedGraph<Int, Int>(vertices: Array(0 ..< 100), edges: [(0, 1, 3), (0, 2, 4)] + detour)
            let network = ResidualNetwork(graph: graph, source: 0, sink: 1, capacityCost: .uniform(1))
            var search = ReducedCostSearch(costs: network.originals.map { graph[$0] }, vertexCount: 100, distances: [])
            let found = search.cheapestAugmentingPath(in: network)
            let path = try #require(found)
            #expect(path.unitCost.value == 3)
            #expect(search.settled == [0])
        }

        @Test func infiniteCostsLeaveTheOtherRoutesUsable() {
            let graph = WeightedGraph<String, Double>(edges: [("s", "a", .infinity), ("a", "t", 1), ("s", "b", 2), ("b", "t", 0.5)])
            let result = graph.minimumCostFlow(from: "s", to: "t", capacity: .uniform(1), unitCost: .value, demand: 1)
            #expect(result.isFeasible)
            #expect(result.totalCost == 2.5)
        }

        /// Infinite costs keep the search that allows negative costs. The second path has to undo the first assignment.
        @Test func reroutesThroughABackwardArcDespiteAnInfiniteCost() {
            let graph = WeightedGraph<String, Double>(edges: [
                ("s", "alice", 0), ("s", "bob", 0), ("alice", "first", 1), ("alice", "second", 2), ("bob", "first", 2), ("bob", "second", .infinity),
                ("first", "t", 0), ("second", "t", 0),
            ])
            let result = graph.minimumCostFlow(from: "s", to: "t", capacity: .uniform(1), unitCost: .value)
            #expect(result.flowValue == 2)
            #expect(result.totalCost == 4)
        }

        // MARK: - Narrow integers

        /// The detour costs 200, which Int8 cannot hold. The direct edge costs 5.
        @Test func expensivePathsCanCostMoreThanTheTypeHolds() {
            let costs: [Int8] = [100, 5, 100]
            let roads = WeightedGraph<String, Int8>(edges: [("s", "a", 1), ("s", "t", 1), ("a", "t", 1)])
            let prices = Dictionary(uniqueKeysWithValues: zip(roads.edges(), costs))
            let result = roads.minimumCostFlow(from: "s", to: "t", capacity: .value, unitCost: .edge { prices[$0]! }, demand: 1)
            #expect(result.isFeasible)
            #expect(result.totalCost == 5)
        }

        /// Two units earn 100 each before one unit pays 100. Only the total of -100 fits Int8.
        @Test func partialCostsCanLeaveTheValueType() {
            let roads = WeightedGraph<String, Int8>(edges: [("s", "a", 2), ("a", "t", 2), ("s", "t", 1)])
            var totals: [Int8] = []
            typealias Strategy = SuccessiveShortestPaths<WeightedGraph<String, Int8>, Int8>
            let strategy = Strategy(
                capacity: .value,
                unitCost: .edge { $0.source == "a" ? 0 : $0.destination == "a" ? -100 : 100 }
            )
            let observed = strategy.observing(Strategy.EventCases.iterationCompleted) { totals.append($0.totalCost) }
            let result = roads.minimumCostFlow(from: "s", to: "t", using: observed)
            #expect(result.flowValue == 3)
            #expect(result.totalCost == -100)
            #expect(totals == [.min, -100])
        }

        /// Five edges per route make the partial total exceed two machine words.
        /// Equal shipments at opposite prices leave exactly zero cost.
        @Test func largeShipmentsOffsetAcrossLongPaths() {
            let price = Int.max
            let amount = Int.max / 2
            let graph = WeightedGraph<Int, Int>(edges: [
                (0, 1, -price), (1, 2, -price), (2, 3, -price), (3, 4, -price), (4, 9, -price),
                (0, 5, price), (5, 6, price), (6, 7, price), (7, 8, price), (8, 9, price),
            ])
            typealias Strategy = SuccessiveShortestPaths<WeightedGraph<Int, Int>, Int>
            var totals: [Int] = []
            let strategy = Strategy(capacity: .uniform(amount), unitCost: .value)
                .observing(Strategy.EventCases.iterationCompleted) { totals.append($0.totalCost) }
            let result = graph.minimumCostFlow(from: 0, to: 9, using: strategy)
            #expect(result.flowValue == 2 * amount)
            #expect(result.totalCost == 0)
            #expect(totals == [.min, 0])
        }

        #if compiler(>=6.0)
            @Test func productHighWordCanExceedInt() {
                if #available(macOS 15, iOS 18, watchOS 11, tvOS 18, visionOS 2, *) {
                    let amount = Int128.max / 2
                    let graph = WeightedGraph<Int, Int128>(edges: [(0, 1, -Int128.max), (0, 1, Int128.max - 1)])
                    let result = graph.minimumCostFlow(from: 0, to: 1, capacity: .uniform(amount), unitCost: .value)
                    #expect(result.flowValue == 2 * amount)
                    #expect(result.totalCost == -amount)
                }
            }
        #endif

        @Test func narrowProductsAgreeWithMachineIntegers() {
            let words: [Int8] = [.min, -127, -1, 0, 1, 126, .max]
            for wraps in [-257, -2, -1, 0, 1, 2, 257] {
                for word in words {
                    let price = RelaxationDistance(word, wraps: wraps)
                    for amount: Int8 in [1, 2, 63, 126, 127] {
                        var cost = FlowCost<Int8>()
                        cost.add(RelaxationDistance(37), times: 1)
                        cost.add(price, times: amount)
                        let expected = 37 + (wraps * 256 + Int(word)) * Int(amount)
                        #expect(cost.exactValue == Int8(exactly: expected))
                        #expect(cost.nearestValue == Int8(clamping: expected))
                        cost.add(.zero - price, times: amount)
                        #expect(cost.exactValue == 37)
                    }
                }
            }
        }

        /// A credit at the end can bring an expensive path back into range.
        @Test func aNegativeCostCanBringAPathBackIntoRange() {
            let costs: [Int8] = [100, 100, -100]
            let roads = WeightedGraph<String, Int8>(edges: [("s", "a", 1), ("a", "b", 1), ("b", "t", 1)])
            let prices = Dictionary(uniqueKeysWithValues: zip(roads.edges(), costs))
            let result = roads.minimumCostFlow(from: "s", to: "t", capacity: .value, unitCost: .edge { prices[$0]! })
            #expect(result.flowValue == 1)
            #expect(result.totalCost == 100)
        }

        // MARK: - Using `.using:` overload explicitly

        @Test func usingAlgorithmOverload() {
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let t = graph.addVertex { $0.label = "t" }
            graph.addEdge(from: s, to: t) {
                $0.weight = 3.0
                $0.unitCost = 4.0
            }

            let result = graph.minimumCostFlow(
                from: s,
                to: t,
                using: .successiveShortestPaths(
                    capacity: .property(\.weight),
                    unitCost: .property(\.unitCost)
                )
            )

            #expect(result.flowValue == 3.0)
            #expect(result.totalCost == 12.0)
        }
    }
#endif
