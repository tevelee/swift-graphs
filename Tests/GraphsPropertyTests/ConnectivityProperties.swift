#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import PropertyBased
    import Testing

    /// Component, cycle and ordering results checked against reachability over the generated edge list.
    @Suite(.replaySeed)
    struct ConnectivityProperties {

        @Test func strongComponentsAreMutualReachabilityClasses() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let expected = spec.strongComponents
                let tarjan = built.graph.stronglyConnectedComponents(using: .tarjan()).components
                let kosaraju = built.graph.stronglyConnectedComponents(using: .kosaraju()).components
                for (name, components) in [("Tarjan", tarjan), ("Kosaraju", kosaraju)] {
                    let groups = components.map { $0.map(built.id) }
                    #expect(groups.map(\.count).reduce(0, +) == spec.vertexCount, "\(name) covers each vertex once")
                    #expect(Set(groups.map(Set.init)) == expected, "\(name) components")
                }
            }
        }

        @Test func connectedComponentsAreWeakReachabilityClasses() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let expected = spec.weakComponents
                let dfs = undirected.connectedComponents(using: .dfs()).components
                let unionFind = undirected.connectedComponents(using: .unionFind()).components
                for (name, components) in [("DFS", dfs), ("union–find", unionFind)] {
                    let groups = components.map { $0.map(built.id) }
                    #expect(groups.map(\.count).reduce(0, +) == spec.vertexCount, "\(name) covers each vertex once")
                    #expect(Set(groups.map(Set.init)) == expected, "\(name) components")
                }
                #expect(undirected.isConnected() == (expected.count == 1), "isConnected")
            }
        }

        @Test func cycleDetectionMatchesReachability() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let expected = spec.hasDirectedCycle
                #expect(built.graph.isCyclic() == expected, "isCyclic")
                #expect(built.graph.topologicalSort(using: .kahn()).hasCycle == expected, "Kahn")
                #expect(built.graph.topologicalSort(using: .dfs()).hasCycle == expected, "DFS")
            }
        }

        /// Orienting every edge from lower to higher rank produces a DAG; any topological order must respect each arc.
        @Test func topologicalOrderRespectsEveryArcOfADAG() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false), GraphGen.keys) { spec, keys in
                let dag = spec.orientedByRank(keys)
                let built = Built(dag)
                for (name, result) in [("Kahn", built.graph.topologicalSort(using: .kahn())), ("DFS", built.graph.topologicalSort(using: .dfs()))] {
                    let order = result.sortedVertices.map(built.id)
                    #expect(!result.hasCycle, "\(name) reports a cycle in a DAG")
                    #expect(order.sorted() == Array(dag.vertices), "\(name) order is a permutation")
                    let position = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
                    let backward = dag.arcs.filter { (position[$0.source] ?? 0) >= (position[$0.target] ?? 0) }
                    #expect(backward.isEmpty, "\(name) order puts these arcs backward: \(backward)")
                }
            }
        }

        /// Enumerate edge IDs in the input, without using the graph's order or a distance algorithm.
        @Test func dagPropagationMatchesEveryRoute() async {
            let inputs = GraphGen.graph(weights: -5 ... 5, loops: false)
            await propertyCheck(count: iterations, input: inputs, GraphGen.keys) { input, keys in
                let spec = input.orientedByRank(keys)
                let built = Built(spec)
                guard let dag = built.graph.acyclicView() else {
                    Issue.record("Rejected a graph oriented by rank: \(spec)")
                    return
                }
                let weight = dag.costFromBase(built.weight)
                for s in spec.vertices {
                    let source = built.vertices[s]
                    var expected: [Built.Vertex: [[Int]]] = [:]
                    for t in spec.vertices {
                        // Only the empty path returns to its source in a DAG.
                        let routes = s == t ? [[]] : spec.looplessRoutes(from: s, to: t)
                        expected[built.vertices[t]] = routes.sorted { $0.lexicographicallyPrecedes($1) }
                    }
                    func extend(_ paths: [[Int]], _ edge: Built.Edge) -> [[Int]] {
                        paths.map { $0 + [built.id(edge)] }
                    }
                    let paths = dag.propagated(initial: { $0 == source ? [[]] : [] }, along: extend, combining: +)
                    var stored = DictionaryPropertyMap<Built.Vertex, [[Int]]>(defaultValue: [])
                    stored[source] = [[]]
                    let complete = dag.propagate(storingIn: &stored, along: extend, combining: +)
                    #expect(complete)
                    #expect(paths?.count == spec.vertexCount)
                    for (target, routes) in expected {
                        let returned = paths?[target]?.sorted { $0.lexicographicallyPrecedes($1) }
                        let written = stored[target].sorted { $0.lexicographicallyPrecedes($1) }
                        #expect(returned == routes, "returned paths from \(s) to \(built.id(target))")
                        #expect(written == routes, "stored paths from \(s) to \(built.id(target))")
                    }
                    let costs = expected.mapValues { routes in
                        routes.map { route in route.reduce(0.0) { $0 + Double(spec.arcs[$1].weight) } }
                    }
                    #expect(dag.pathCounts(from: source) == expected.mapValues(\.count))
                    #expect(dag.checkedShortestDistances(from: source, weight: weight) == costs.compactMapValues { $0.min() })
                    #expect(dag.checkedLongestDistances(from: source, weight: weight) == costs.compactMapValues { $0.max() })
                    for (target, routes) in expected {
                        let view = dag.longestPathSubgraph(from: source, to: target, weight: weight)
                        guard let totals = costs[target], let longest = totals.max() else {
                            #expect(view == nil)
                            continue
                        }
                        guard let view else {
                            Issue.record("Missing critical paths from \(s) to \(built.id(target))")
                            continue
                        }
                        let winners = zip(routes, totals).compactMap { route, cost in cost == longest ? route : nil }
                        let edges = Set(winners.joined())
                        let vertices = Set(edges.map { spec.arcs[$0].source } + [built.id(target)])
                        #expect(view.edges().map(built.id).sorted() == edges.sorted())
                        #expect(Set(view.vertices().map(built.id)) == vertices)
                        #expect(view.pathCounts(from: source)?[target] == winners.count)
                    }
                }
            }
        }

        /// Delete one base edge at a time, keeping parallel and reciprocal edges distinct.
        @Test func bridgesMatchEdgeDeletion() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let result = undirected.articulationPoints()
                let expected = spec.bridges
                let actual = result.bridges.map { built.id($0.base) }.sorted()
                #expect(actual == expected)
                for vertex in built.vertices {
                    for edge in undirected.outgoingEdges(of: vertex) {
                        #expect(result.isBridge(edge) == expected.contains(built.id(edge.base)))
                    }
                }
            }
        }

        @Test func oneWayEdgesMatchUndirectedDeletion() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                // Orient every edge toward the lower endpoint, keeping parallel occurrences.
                let pairs = spec.arcs.map { (max($0.source, $0.target), min($0.source, $0.target)) }
                var graph = InlineGraph<Int, SimpleEdge<Int>>()
                for v in spec.vertices { _ = graph.addVertex(v) }
                for (u, v) in pairs { _ = graph.addEdge(from: u, to: v) }
                let result = graph.articulationPoints()
                let expected = spec.bridges.map { SimpleEdge(source: pairs[$0].0, destination: pairs[$0].1) }
                #expect(Set(result.bridges) == Set(expected))
                let cuts = spec.vertices.filter { v in
                    var removed = spec
                    removed.arcs.removeAll { $0.source == v || $0.target == v }
                    return removed.weakComponents.count > spec.weakComponents.count + 1
                }
                #expect(result.cutVertices == Set(cuts))
            }
        }

        @Test func aSinkCanBeACutVertexBetweenParallelEdgesAndABridge() {
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (2, 1)])
            let result = graph.articulationPoints()
            #expect(result.cutVertices == [1])
            #expect(result.bridges == [SimpleEdge(source: 2, destination: 1)])
        }

        /// A vertex is a cut vertex when deleting it splits its weak component.
        @Test func articulationPointsMatchVertexDeletion() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let actual = Set(built.graph.undirected().articulationPoints().cutVertices.map(built.id))
                let baseline = spec.weakComponents.count
                let expected = Set(
                    spec.vertices.filter { v in
                        var removed = spec
                        removed.arcs = spec.arcs.filter { $0.source != v && $0.target != v }
                        // Deleting v leaves it isolated; that singleton accounts for one extra component.
                        return removed.weakComponents.count - 1 > baseline
                    }
                )
                #expect(actual == expected)
            }
        }
    }

    extension GraphSpec {
        fileprivate func orientedByRank(_ keys: [Int]) -> GraphSpec {
            let rank = permutation(keys, count: vertexCount)
            var dag = self
            dag.arcs = arcs.map { rank[$0.source] < rank[$0.target] ? $0 : Arc(source: $0.target, target: $0.source, weight: $0.weight) }
            return dag
        }
    }
#endif
