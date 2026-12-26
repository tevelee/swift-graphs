#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import GraphChecks
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct PlannerProperties {
        @Test func informedRepairsMatchLooplessRoutes() async {
            // Vertices in the same pair can be joined for free. Every edit
            // preserves the coordinate distance as a consistent lower bound.
            func estimate(_ u: Int, _ v: Int) -> UInt { UInt(abs(u / 2 - v / 2)) }
            await exercise(heuristic: estimate) { arc, value in
                estimate(arc.source, arc.target) + UInt(value)
            }
        }

        @Test func floatingRepairsMatchTravelOrder() async {
            let costs = [0.0, 0.1, 0.2, 1, 2, 9_007_199_254_740_992]
            await exercise(heuristic: nil) { _, value in Nonnegative(costs[value]) }
        }

        private typealias Step = (endpoint: Int, edits: [(Int, Int)])

        private func exercise<W: NonnegativeWeight>(
            heuristic: ((Int, Int) -> W.Distance)?,
            cost: (Arc, Int) -> W
        ) async {
            // Negative edit codes close or restore an edge. Other codes set a new cost.
            let graphs = GraphGen.graph(edges: 1 ... 12, weights: 0 ... 5)
            let edits = zip(Gen.int(in: 0 ... 11), Gen.int(in: -2 ... 5)).array(of: 0 ... 3)
            let steps = zip(GraphGen.vertex, edits).array(of: 1 ... 12)
            await propertyCheck(count: iterations, input: graphs, GraphGen.vertex, steps) { spec, anchor, requests in
                for forward in [false, true] {
                    check(spec, fixed: anchor % spec.vertexCount, steps: requests, forward: forward, heuristic: heuristic, cost: cost)
                }
            }
        }

        private func check<W: NonnegativeWeight>(
            _ spec: GraphSpec,
            fixed: Int,
            steps: [Step],
            forward: Bool,
            heuristic: ((Int, Int) -> W.Distance)?,
            cost: (Arc, Int) -> W
        ) {
            let graph = SinglePassGraph(spec)
            let base = spec.arcs.map { cost($0, $0.weight) }
            let weight = CostDefinition<SinglePassGraph, W>.edge { base[$0] }
            let move: (Int) -> Void
            let change: (W?, Int) -> Void
            let restore: (Int) -> Void
            let distance: () -> W.Distance?
            let path: () -> GraphPath<Int, Int>?
            if forward {
                let plan = graph.planner(from: fixed, to: fixed, using: .lpaStar(weight: weight, heuristic: heuristic))
                move = plan.moveGoal
                change = plan.setCost
                restore = plan.restoreCost
                distance = plan.distance
                path = plan.path
            } else {
                let plan = graph.planner(from: fixed, to: fixed, using: .dStarLite(weight: weight, heuristic: heuristic))
                move = plan.moveStart
                change = plan.setCost
                restore = plan.restoreCost
                distance = plan.distance
                path = plan.path
            }

            // Keep the original edge IDs when closing one of several parallel edges.
            var costs = base.map { Optional($0.distance) }
            func total(_ edges: [Int]) -> W.Distance? {
                var sum = W.Distance.zero
                for edge in edges {
                    guard costs.indices.contains(edge), let value = costs[edge] else { return nil }
                    sum += value
                }
                return sum
            }

            for (index, step) in steps.enumerated() {
                let endpoint = step.endpoint % spec.vertexCount
                move(endpoint)
                for (id, value) in step.edits {
                    let edge = id % base.count
                    switch value {
                        case -2:
                            change(nil, edge)
                            costs[edge] = nil
                        case -1:
                            restore(edge)
                            costs[edge] = base[edge].distance
                        default:
                            let replacement = cost(spec.arcs[edge], value)
                            change(replacement, edge)
                            costs[edge] = replacement.distance
                    }
                }

                let (source, target) = forward ? (fixed, endpoint) : (endpoint, fixed)
                let routes = source == target ? [[]] : spec.looplessRoutes(from: source, to: target)
                let expected = routes.compactMap(total).min()
                let context = Comment(rawValue: "\(forward ? "LPA*" : "D* Lite") step \(index), \(source) → \(target), seed \(Replay.currentSeed ?? "unknown")")
                #expect(distance() == expected, context)
                let result = path()
                #expect((result != nil) == (expected != nil), context)
                if let result {
                    let route = Route(source: result.source, destination: result.destination, vertices: result.vertices, edges: result.edges)
                    #expect((try? spec.walkCost(route, from: source, to: target)) != nil, context)
                    #expect(routes.contains(result.edges), context)
                    #expect(total(result.edges) == expected, context)
                }
                #expect(!graph.reopened, context)
            }
        }
    }
#endif
