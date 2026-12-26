#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import PropertyBased
    import Testing

    /// Minimum-cost flows are checked against their optimality certificate: the flow respects every
    /// capacity and conserves flow, carries the demanded amount or else the maximum, and leaves no
    /// negative-cost cycle in the residual network. Arc weights are capacities.
    @Suite(.replaySeed)
    struct MinimumCostFlowProperties {
        /// Two workers (1, 2) can each take either job (3, 4). Each edge carries at most one unit.
        @Test func twoJobFlowsMatchTheCheapestAssignments() {
            let neighbors = [[1, 2], [3, 4], [3, 4], [5], [5], []]
            let graph = LazyIncidenceGraph(neighbors: { (v: Int) in neighbors[v] }).snapshot(reachableFrom: [0])
            let prices = [-1.0, 0.0, 1.0, 2.0]
            let rows = prices.flatMap { first in prices.map { (first, $0) } }
            for (a, b) in rows {
                for (c, d) in rows {
                    let costs = [[a, b], [c, d]]
                    let unitCost = CostDefinition<IncidenceSnapshot<Int, SimpleEdge<Int>>, Double> { edge, _ in
                        guard edge.source == 1 || edge.source == 2 else { return 0 }
                        return costs[edge.source - 1][edge.destination - 3]
                    }
                    // One unit takes the cheapest job. Two require one of the two complete assignments.
                    // At 1.5 units, half of each optimum suffices, even if the first job must change hands.
                    let one = min(a, b, c, d)
                    let both = min(a + d, b + c)
                    for (demand, expected) in [(1.0, one), (1.5, (one + both) / 2), (2.0, both)] {
                        let result = graph.minimumCostFlow(from: 0, to: 5, capacity: .uniform(1), unitCost: unitCost, demand: demand)
                        if !result.isFeasible || result.flowValue != demand || result.totalCost != expected {
                            Issue.record("Costs \(costs), demand \(demand), expected cost \(expected), got \(result)")
                            return
                        }
                    }
                }
            }
        }

        @Test func successiveShortestPathsCarryAnOptimalityCertificate() async {
            let costs = Gen.int(in: 0 ... 9).array(of: 14)
            let potentials = Gen.int(in: -4 ... 4).array(of: GraphGen.maximumVertices)
            let demand = Gen.int(in: -1 ... 12)
            let ends = zip(GraphGen.vertex, GraphGen.vertex)
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 6), ends, zip(costs, potentials), demand) { spec, ends, prices, pick in
                guard spec.vertexCount > 1 else { return }
                let s = ends.0 % spec.vertexCount
                let t = (s + 1 + ends.1 % (spec.vertexCount - 1)) % spec.vertexCount
                let (base, potentials) = prices
                let demand = pick < 0 ? nil : Double(pick)
                // Shifting costs by potentials adds negative costs but no negative cycle, and changes the
                // cost of any s-t flow of value F by exactly F * (p(t) - p(s)).
                let original = spec.arcs.indices.map { base[$0] }
                let shifted = spec.arcs.indices.map { original[$0] + potentials[spec.arcs[$0].target] - potentials[spec.arcs[$0].source] }
                let flows = [original, shifted].map { FlowProblem(spec: spec, costs: $0, source: s, sink: t, demand: demand).check() }
                if let first = flows[0], let second = flows[1] {
                    let offset = first.flowValue * Double(potentials[t] - potentials[s])
                    verify(
                        first.flowValue == second.flowValue && second.totalCost == first.totalCost + offset,
                        else: Counterexample(
                            summary: "shifting costs by vertex potentials changed the optimum by more than flow × (p(t) − p(s))",
                            call: "graph.minimumCostFlow(from: v[\(s)], to: v[\(t)], capacity: .property(\\.weight), unitCost: .property(\\.unitCost))",
                            spec: spec,
                            expected: "flow \(first.flowValue), cost \(first.totalCost) + \(offset)",
                            actual: "flow \(second.flowValue), cost \(second.totalCost)",
                            input: FlowProblem(spec: spec, costs: shifted, source: s, sink: t, demand: demand).listing
                        )
                    )
                }
            }
        }

        /// Flow can use an undirected edge either way, as if the graph stored it once in each direction.
        @Test func undirectedFlowsCostAsMuchAsFlowsOverPairsOfEdges() async {
            let costs = Gen.int(in: 0 ... 9).array(of: 14)
            let demand = Gen.int(in: -1 ... 12)
            let ends = zip(GraphGen.vertex, GraphGen.vertex)
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 6), ends, costs, demand) { spec, ends, prices, pick in
                guard spec.vertexCount > 1 else { return }
                let s = ends.0 % spec.vertexCount
                let t = (s + 1 + ends.1 % (spec.vertexCount - 1)) % spec.vertexCount
                let demand = pick < 0 ? nil : Double(pick)
                var pairs = spec
                pairs.arcs += spec.arcs.map { Arc(source: $0.target, target: $0.source, weight: $0.weight) }
                let prices = Array(prices.prefix(spec.arcs.count))
                guard let expected = FlowProblem(spec: pairs, costs: prices + prices, source: s, sink: t, demand: demand).check() else { return }

                let built = Built(spec)
                let ids = built.edgeIDs
                let undirected = built.graph.undirected()
                let result = undirected.minimumCostFlow(
                    from: built.vertices[s],
                    to: built.vertices[t],
                    capacity: undirected.costFromBase(built.weight),
                    unitCost: .init { edge, _ in Double(prices[ids[edge.base]!]) },
                    demand: demand
                )
                #expect(result.flowValue == expected.flowValue && result.isFeasible == expected.isFeasible, "\(spec.listing), \(s)–\(t)")
                #expect(result.totalCost == expected.totalCost, "\(spec.listing), \(s)–\(t)")
                var net = Array(repeating: 0.0, count: spec.vertexCount)
                var cost = 0.0
                for (id, arc) in spec.arcs.enumerated() {
                    let along = result.flow(through: .init(base: built.edges[id], flipped: false))
                    let against = result.flow(through: .init(base: built.edges[id], flipped: true))
                    #expect(min(along, against) == 0 && max(along, against) <= Double(arc.weight), "\(spec.listing), \(s)–\(t)")
                    net[arc.source] += along - against
                    net[arc.target] -= along - against
                    cost += (along + against) * Double(prices[id])
                }
                #expect(cost == result.totalCost)
                #expect(net == spec.vertices.map { $0 == s ? result.flowValue : ($0 == t ? -result.flowValue : 0) })
            }
        }
    }

    /// A flow network from a spec: arc `i` has capacity `spec.arcs[i].weight` and unit cost `costs[i]`.
    struct FlowProblem {
        let spec: GraphSpec
        let costs: [Int]
        let source: Int
        let sink: Int
        let demand: Double?

        var listing: String {
            let arcs = spec.arcs.indices.map { "\(spec.arcs[$0].source)→\(spec.arcs[$0].target) cap \(spec.arcs[$0].weight) cost \(costs[$0])" }
            let wanted = demand.map { "demand \($0)" } ?? "maximum flow"
            return "\(spec.vertexCount) vertices; \(arcs.isEmpty ? "no edges" : arcs.joined(separator: ", ")); \(source) to \(sink), \(wanted)"
        }

        /// Runs Successive Shortest Paths, reports any certificate violation, and returns the result.
        @discardableResult
        func check(sourceLocation: SourceLocation = #_sourceLocation) -> MinimumCostFlowResult<Built.Vertex, Built.Edge, Double>? {
            let built = Built(spec)
            let ids = built.edgeIDs
            let costs = costs
            let unitCost = CostDefinition<AdjacencyList, Double> { edge, _ in Double(costs[ids[edge]!]) }
            // Reconstruct the flow from events alone. A backward residual arc must update
            // the flow on the original edge, even if a reciprocal edge exists.
            typealias Algorithm = SuccessiveShortestPaths<AdjacencyList, Double>
            var observed = Array(repeating: 0.0, count: spec.arcs.count)
            var completed = 0.0
            var augmenting = 0.0
            let algorithm = Algorithm(capacity: built.weight, unitCost: unitCost)
                .observing(Algorithm.EventCases.pathAugmentationStarted) { path in
                    #expect(augmenting == 0 && path.flow > 0)
                    augmenting = path.flow
                }
                .observing(Algorithm.EventCases.flowUpdated) { update in
                    guard let id = ids[update.edge] else {
                        Issue.record("Flow update for an unknown edge")
                        return
                    }
                    #expect(augmenting > 0 && abs(observed[id] - update.flow) == augmenting)
                    #expect((0 ... Double(spec.arcs[id].weight)).contains(update.flow))
                    observed[id] = update.flow
                }
                .observing(Algorithm.EventCases.iterationCompleted) { step in
                    #expect(augmenting > 0 && step.totalFlow == completed + augmenting)
                    completed = step.totalFlow
                    augmenting = 0
                    var net = Array(repeating: 0.0, count: spec.vertexCount)
                    var cost = 0.0
                    for (id, arc) in spec.arcs.enumerated() {
                        net[arc.source] += observed[id]
                        net[arc.target] -= observed[id]
                        cost += observed[id] * Double(costs[id])
                    }
                    #expect(cost == step.totalCost)
                    #expect(net == spec.vertices.map { $0 == source ? completed : ($0 == sink ? -completed : 0) })
                }
            let result = built.graph.minimumCostFlow(
                from: built.vertices[source],
                to: built.vertices[sink],
                demand: demand,
                using: algorithm
            )
            let problem = self.problem(result, built)
            let flows = spec.arcs.indices.map { result.flow(through: built.edges[$0]) }
            #expect(augmenting == 0 && completed == result.flowValue)
            #expect(observed == flows)
            let setup =
                ["var graph = AdjacencyList()", "let v = (0 ..< \(spec.vertexCount)).map { _ in graph.addVertex() }"]
                + spec.arcs.indices.map { i in
                    let arc = spec.arcs[i]
                    return "graph.addEdge(from: v[\(arc.source)], to: v[\(arc.target)]) { $0.weight = \(arc.weight); $0.unitCost = \(costs[i]) }"
                }
            verify(
                problem == nil,
                else: Counterexample(
                    summary: "Successive Shortest Paths returned a flow that is not a minimum-cost flow: \(problem ?? "")",
                    call: "graph.minimumCostFlow(from: v[\(source)], to: v[\(sink)], capacity: .property(\\.weight), unitCost: .property(\\.unitCost)"
                        + (demand.map { ", demand: \($0))" } ?? ")"),
                    spec: spec,
                    expected: "a feasible flow of the demanded or maximum value with no negative residual cycle",
                    actual: "flow \(result.flowValue), cost \(result.totalCost), feasible \(result.isFeasible), arc flows \(flows)",
                    input: listing,
                    setup: setup
                ),
                sourceLocation: sourceLocation
            )
            return problem == nil ? result : nil
        }

        private func problem(_ result: MinimumCostFlowResult<Built.Vertex, Built.Edge, Double>, _ built: Built) -> String? {
            guard result.edgeFlows.keys.allSatisfy({ built.edgeIDs[$0] != nil }) else { return "a flow on an edge outside the graph" }
            let flows = spec.arcs.indices.map { result.flow(through: built.edges[$0]) }
            var net = Array(repeating: 0.0, count: spec.vertexCount)
            var cost = 0.0
            for (i, arc) in spec.arcs.enumerated() {
                guard flows[i] >= 0, flows[i] <= Double(arc.weight) else { return "arc \(i) carries \(flows[i]) with capacity \(arc.weight)" }
                net[arc.source] += flows[i]
                net[arc.target] -= flows[i]
                cost += flows[i] * Double(costs[i])
            }
            for v in spec.vertices where v != source && v != sink && net[v] != 0 {
                return "vertex \(v) does not conserve flow (net outflow \(net[v]))"
            }
            guard net[source] == result.flowValue, net[sink] == -result.flowValue else {
                return "flowValue \(result.flowValue) but the source sends \(net[source]) and the sink receives \(-net[sink])"
            }
            guard cost == result.totalCost else { return "totalCost \(result.totalCost) but the arc flows cost \(cost)" }
            let maximum = Double(spec.maximumFlowValue(from: source, to: sink))
            let wanted = demand.map { min($0, maximum) } ?? maximum
            guard result.flowValue == wanted else { return "flow \(result.flowValue), but the demanded or maximum value is \(wanted)" }
            let feasible = demand.map { $0 <= maximum } ?? true
            guard result.isFeasible == feasible else { return "isFeasible is \(result.isFeasible), expected \(feasible)" }
            // Residual arcs: unused capacity forward at the arc's cost, used flow backward at minus the cost.
            var residual: [(from: Int, to: Int, cost: Int)] = []
            for (i, arc) in spec.arcs.enumerated() {
                if flows[i] < Double(arc.weight) { residual.append((arc.source, arc.target, costs[i])) }
                if flows[i] > 0 { residual.append((arc.target, arc.source, -costs[i])) }
            }
            var distance = Array(repeating: 0, count: spec.vertexCount)
            for round in 0 ... spec.vertexCount {
                var changed = false
                for arc in residual where distance[arc.from] + arc.cost < distance[arc.to] {
                    distance[arc.to] = distance[arc.from] + arc.cost
                    changed = true
                }
                if !changed { break }
                if round == spec.vertexCount { return "the residual network has a negative-cost cycle, so a cheaper flow of the same value exists" }
            }
            return nil
        }
    }

    extension GraphSpec {
        /// Maximum flow value by augmenting paths on summed arc weights, ignoring loops.
        func maximumFlowValue(from source: Int, to sink: Int) -> Int {
            var capacity = Array(repeating: Array(repeating: 0, count: vertexCount), count: vertexCount)
            for arc in arcs where arc.source != arc.target { capacity[arc.source][arc.target] += arc.weight }
            var total = 0
            while true {
                var previous = Array(repeating: -1, count: vertexCount)
                previous[source] = source
                var queue = [source]
                while let u = queue.first, previous[sink] == -1 {
                    queue.removeFirst()
                    for v in vertices where previous[v] == -1 && capacity[u][v] > 0 {
                        previous[v] = u
                        queue.append(v)
                    }
                }
                guard previous[sink] != -1 else { return total }
                var bottleneck = Int.max
                var v = sink
                while v != source {
                    bottleneck = min(bottleneck, capacity[previous[v]][v])
                    v = previous[v]
                }
                v = sink
                while v != source {
                    capacity[previous[v]][v] -= bottleneck
                    capacity[v][previous[v]] += bottleneck
                    v = previous[v]
                }
                total += bottleneck
            }
        }
    }
#endif
