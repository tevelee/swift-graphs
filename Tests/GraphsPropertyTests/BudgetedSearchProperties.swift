#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import GraphChecks
    import Graphs
    import PropertyBased
    import Testing

    extension ShortestPathProperties {
        @Test func expansionBudgetsKeepOnlySettledRoutes() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 3), GraphGen.vertex) { spec, pick in
                checkSearches(spec, from: pick % spec.vertexCount)
            }
        }

        // Minimal counterexamples from mutation testing. A free edge can leave a
        // tentative label, and improving a parallel offer can leave a stale item.
        @Test func tentativeLabelsAndStaleOffers() {
            let free = GraphSpec(vertexCount: 2, arcs: [Arc(source: 0, target: 1, weight: 0)])
            checkSearches(free, from: 0)

            let improved = GraphSpec(
                vertexCount: 3,
                arcs: [
                    Arc(source: 2, target: 0, weight: 1),
                    Arc(source: 2, target: 0, weight: 0),
                    Arc(source: 0, target: 1, weight: 1),
                ]
            )
            checkSearches(improved, from: 2)
        }

        private func checkSearches(_ spec: GraphSpec, from source: Int) {
            let built = Built(spec)
            let weight = CostDefinition<AdjacencyList, Nonnegative<Int>>.nonnegative(built.capacity)
            let dijkstra = Dijkstra(weight: weight)
            checkBudgets(built, from: source, using: dijkstra)
            checkBudgets(built, from: source, using: dijkstra.skippingSettledDestinations())

            var unit = spec
            for index in unit.arcs.indices { unit.arcs[index].weight = 1 }
            checkBudgets(Built(unit), from: source, using: BreadthFirstSearch<AdjacencyList>())
        }

        // A budget can split a tie. Check the multiset of costs and each returned
        // witness independently, allowing any order among equally cheap vertices.
        private func checkBudgets<A>(
            _ built: Built,
            from source: Int,
            using strategy: A
        )
        where
            A: SingleSourceShortestPathAlgorithm<AdjacencyList, Int> & ShortestDistancesAlgorithm<AdjacencyList, Int>
                & ShortestPathUntilAlgorithm & ShortestDistanceAlgorithm & ExpansionLimitConfigurable,
            A.Event: VertexExaminedEvent, A.Event.ExaminedVertex == Built.Vertex
        {
            let optimum = built.spec.distances(from: source)
            let costs = optimum.compactMap { $0 }.sorted()
            let graph = built.graph
            let start = built.vertices[source]
            // Every farthest vertex is a goal. The first matching expansion has
            // a known rank, even if several vertices tie for that distance.
            let goals = Set(built.vertices.filter { optimum[built.id($0)] == costs.last })
            let cheaper = costs.prefix { $0 != costs.last }.count
            for budget in 0 ... (costs.count + 1) {
                let limited = strategy.stoppingAfterExpanding(budget)
                let expected = Array(costs.prefix(budget))
                let complete = budget >= costs.count
                let row = graph.shortestPaths(from: start, using: limited)
                let labels = built.vertices.map { row.distance(to: $0)?.finiteValue }
                let context = Comment(rawValue: "\(A.self), source \(source), budget \(budget), \(built.spec.listing), seed \(Replay.currentSeed ?? "unknown")")
                let nearest = budget > cheaper ? costs.last : nil
                let distance = graph.shortestDistance(from: start, until: goals.contains, using: limited)
                var examined: [Built.Vertex] = []
                let observed = limited.observing(.vertexExamined) { examined.append($0) }
                #expect(distance == nearest, context)
                #expect(graph.shortestDistance(from: start, until: goals.contains, using: observed) == nearest, context)
                #expect(examined.count == min(budget, cheaper + 1), context)
                #expect(Set(examined).count == examined.count, context)
                let route = graph.shortestPath(from: start, until: goals.contains, using: limited)
                #expect((route != nil) == (nearest != nil), context)
                if let route {
                    #expect(goals.contains(route.destination), context)
                    let target = built.id(route.destination)
                    let cost = try? built.spec.walkCost(built.route(route), from: source, to: target)
                    #expect(cost == nearest.map(Double.init), context)
                }

                #expect(row.isComplete == complete, context)
                #expect(labels.compactMap { $0 }.sorted() == expected, context)
                #expect(row.bound(to: graph).tree()?.vertexCount == (complete ? costs.count : nil), context)
                for target in built.spec.vertices {
                    let vertex = built.vertices[target]
                    let path = row.path(to: vertex, in: graph)
                    #expect(row.distance(to: vertex) != nil, context)
                    if let cost = labels[target] {
                        #expect(cost == optimum[target], context)
                    } else {
                        #expect(row.predecessors[vertex, default: nil] == nil, context)
                    }
                    do {
                        try built.spec.validateShortestPath(path.map(built.route), from: source, to: target, optimum: labels[target].map(Double.init))
                    } catch {
                        Issue.record("\(context.rawValue), target \(target), \(error)")
                    }
                }

                var map = DictionaryPropertyMap<Built.Vertex, Int?>(defaultValue: nil)
                let finished = graph.shortestDistances(from: start, storingIn: &map, using: limited)
                #expect(finished == complete, context)
                #expect(built.vertices.compactMap { map[$0] }.sorted() == expected, context)
                for target in built.spec.vertices {
                    if let cost = map[built.vertices[target]] { #expect(cost == optimum[target], context) }
                }
            }
        }
    }
#endif
