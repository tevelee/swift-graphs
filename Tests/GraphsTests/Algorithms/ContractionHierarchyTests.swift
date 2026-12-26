#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Foundation
    import Testing

    struct ContractionHierarchyTests {

        @Test func exactBinaryFractionsKeepUpwardSearch() {
            let graph = WeightedGraph<Int, Double> {
                (0, 1, 0.125)
                (1, 2, 0.25)
                (2, 3, 0.5)
            }
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.value), vertexRank: { -$0 })
            #expect(!hierarchy.input.requiresForward(from: 0))
            #expect(hierarchy.shortestDistance(from: 0, to: 3) == 0.875)
        }

        @Test func separateExactComponentsCanHaveDifferentScales() {
            // Combining these costs would round, but no path can use both.
            let graph = WeightedGraph<Int, Double> {
                (0, 1, Double(1 << 53))
                (2, 3, 0.125)
            }
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.value))
            for vertex in 0 ... 3 {
                #expect(!hierarchy.input.requiresForward(from: vertex))
            }
            #expect(hierarchy.shortestDistance(from: 2, to: 3) == 0.125)
            #expect(hierarchy.shortestDistance(from: 0, to: 3) == nil)
        }

        @Test func precisionFollowsWeakComponentsAcrossRestore() {
            let prefix = Double(1 << 53)
            let graph = WeightedGraph<Int, Double>(vertices: [3, 5, 1, 0, 2, 4, 6]) {
                (1, 2, 1)
                (2, 3, 1)
                (0, 1, prefix)
                (4, 5, 0.25)
            }
            let prepared = graph.contractionHierarchy(weight: .nonnegative(.value), vertexRank: { -$0 })
            let restored = ContractionHierarchy.restore(from: prepared.snapshot(), graph: graph, weight: .nonnegative(.value))
            for hierarchy in [prepared, restored] {
                for vertex in 0 ... 6 {
                    #expect(hierarchy.input.requiresForward(from: vertex) == (vertex <= 3))
                }
                #expect(hierarchy.shortestDistance(from: 0, to: 3) == prefix)
                #expect(hierarchy.shortestPath(from: 0, to: 3)?.vertices == [0, 1, 2, 3])
                #expect(hierarchy.shortestDistance(from: 4, to: 5) == 0.25)
                #expect(hierarchy.shortestDistance(from: 4, to: 3) == nil)
                #expect(hierarchy.shortestDistance(from: 0, to: 5) == nil)
            }
        }

        @Test func distanceAndPathAgreeAfterAnEarlierMeetingIsImproved() {
            var graph = G()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            let ranks = Dictionary(uniqueKeysWithValues: zip(v, v.indices))
            for (a, b, cost) in [(0, 3, 10.0), (0, 2, 3), (2, 3, 1), (3, 1, 2)] {
                graph.addEdge(from: v[a], to: v[b]) { $0.weight = cost }
            }
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.property(\.weight)), vertexRank: { ranks[$0]! })
            #expect(hierarchy.shortestDistance(from: v[0], to: v[1]) == 6)
            #expect(hierarchy.shortestPath(from: v[0], to: v[1])?.vertices == [v[0], v[2], v[3], v[1]])
        }

        @Test func unpackingAvoidsAFreeLoopThroughTheSource() {
            var graph = G()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            for (a, b, cost) in [(0, 1, 0.0), (1, 3, 0), (3, 0, 0), (1, 2, 2)] {
                graph.addEdge(from: v[a], to: v[b]) { $0.weight = cost }
            }
            let ranks = Dictionary(uniqueKeysWithValues: zip(v, v.indices))
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.property(\.weight)), vertexRank: { ranks[$0]! })
            for start in [0, 1] {
                let route = hierarchy.shortestPath(from: v[start], to: v[2])
                #expect(route?.vertices == Array(v[start ... 2]))
                #expect(route?.edges.count == 2 - start)
                #expect(hierarchy.shortestDistance(from: v[start], to: v[2]) == 2)
            }
        }

        @Test func shortcutKeepsCheapestParallelEdgeAfterRestore() throws {
            var graph = G()
            let middle = graph.addVertex()
            let source = graph.addVertex()
            let target = graph.addVertex()
            graph.addEdge(from: middle, to: target) { $0.weight = 1 }
            let cheap = try #require(graph.addEdge(from: middle, to: target) { $0.weight = 0 })
            let first = try #require(graph.addEdge(from: source, to: middle) { $0.weight = 0 })
            let ranks = [middle: 0, source: 1, target: 2]
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.property(\.weight)), vertexRank: { ranks[$0]! })
            let restored = ContractionHierarchy.restore(from: hierarchy.snapshot(), graph: graph, weight: .nonnegative(.property(\.weight)))
            for ch in [hierarchy, restored] {
                #expect(ch.shortestDistance(from: source, to: target) == 0)
                #expect(ch.shortestPath(from: source, to: target)?.edges == [first, cheap])
            }
        }

        @Test func witnessMustSurviveEarlierContractions() throws {
            var graph = G()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            for (a, b) in [(0, 2), (1, 0), (3, 0), (3, 1)] {
                graph.addEdge(from: v[a], to: v[b])
            }
            let ranks = Dictionary(uniqueKeysWithValues: zip(v, v.indices))
            let ch = graph.contractionHierarchy(weight: .nonnegative(.uniform(0)), vertexRank: { ranks[$0]! })
            #expect(ch.shortestDistance(from: v[3], to: v[2]) == 0)
            let path = ch.shortestPath(from: v[3], to: v[2])
            #expect(path?.vertices.first == v[3])
            #expect(path?.vertices.last == v[2])

            // An unversioned index for this graph could omit the shortcut from 3 to 2.
            // Restore the saved rank order against the original graph to recover it.
            let snapshot = ch.snapshot()
            let legacy = ContractionHierarchySnapshot<G.VertexDescriptor, Double>.EncodedShortcut(source: v[1], target: v[2], weight: 0, via: v[0])
            let encoder = JSONEncoder()
            let data = try JSONSerialization.data(withJSONObject: [
                "vertexLevels": try JSONSerialization.jsonObject(with: encoder.encode(snapshot.vertexLevels)),
                "shortcuts": try JSONSerialization.jsonObject(with: encoder.encode([legacy])),
            ])
            let decoded = try JSONDecoder().decode(ContractionHierarchySnapshot<G.VertexDescriptor, Double>.self, from: data)
            let restored = ContractionHierarchy.restore(from: decoded, graph: graph, weight: .nonnegative(.uniform(0)))
            #expect(restored.shortestDistance(from: v[3], to: v[2]) == 0)
            #expect(restored.shortestPath(from: v[3], to: v[2])?.vertices.last == v[2])
        }

        @Test func shortcutsBypassOnlyLowerRankedVertices() {
            var graph = G()
            let v = (0 ..< 3).map { _ in graph.addVertex() }
            for (a, b) in [(0, 0), (1, 0), (0, 2)] {
                graph.addEdge(from: v[a], to: v[b])
            }
            let ranks = Dictionary(uniqueKeysWithValues: zip(v, v.indices))
            let ch = graph.contractionHierarchy(weight: .nonnegative(.uniform(1)), vertexRank: { ranks[$0]! })
            for (source, shortcuts) in ch.shortcuts {
                for shortcut in shortcuts {
                    #expect(ranks[shortcut.via]! < ranks[source]!)
                    #expect(ranks[shortcut.via]! < ranks[shortcut.target]!)
                }
            }
            #expect(ch.shortestPath(from: v[1], to: v[2])?.vertices == [v[1], v[0], v[2]])
        }

        // MARK: - Helpers

        typealias G = AdjacencyList

        /// A↔B↔C, weights A-B=1, B-C=2 (bidirectional).
        func makeLinearGraph() -> (graph: G, a: G.VertexDescriptor, b: G.VertexDescriptor, c: G.VertexDescriptor) {
            var g = G()
            let a = g.addVertex { $0.label = "A" }
            let b = g.addVertex { $0.label = "B" }
            let c = g.addVertex { $0.label = "C" }
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            g.addEdge(from: b, to: a) { $0.weight = 1.0 }
            g.addEdge(from: b, to: c) { $0.weight = 2.0 }
            g.addEdge(from: c, to: b) { $0.weight = 2.0 }
            return (g, a, b, c)
        }

        /// Triangle: A↔B=4, A↔C=2, B↔C=1.
        func makeTriangleGraph() -> (graph: G, a: G.VertexDescriptor, b: G.VertexDescriptor, c: G.VertexDescriptor) {
            var g = G()
            let a = g.addVertex { $0.label = "A" }
            let b = g.addVertex { $0.label = "B" }
            let c = g.addVertex { $0.label = "C" }
            g.addEdge(from: a, to: b) { $0.weight = 4.0 }
            g.addEdge(from: b, to: a) { $0.weight = 4.0 }
            g.addEdge(from: a, to: c) { $0.weight = 2.0 }
            g.addEdge(from: c, to: a) { $0.weight = 2.0 }
            g.addEdge(from: b, to: c) { $0.weight = 1.0 }
            g.addEdge(from: c, to: b) { $0.weight = 1.0 }
            return (g, a, b, c)
        }

        // MARK: - Struct Skeleton

        @Test func structCanBeInitializedWithKnownData() {
            let (g, a, b, _) = makeLinearGraph()
            let ch = ContractionHierarchy<G, Nonnegative<Double>>(
                input: .init(graph: g, weight: .nonnegative(.uniform(1.0))),
                vertexLevel: [a: 0, b: 1],
                shortcuts: [:],
                shortcutsByTarget: [:],
                shortcutLookup: [:]
            )
            #expect(ch.vertexLevel[a] == 0)
            #expect(ch.vertexLevel[b] == 1)
            #expect(ch.shortcuts.isEmpty)
            #expect(ch.shortcutLookup.isEmpty)
        }
        // MARK: - Witness Search

        /// The targets that a route can reach within their limit.
        private func witnessed(
            from source: G.VertexDescriptor,
            to targets: [(vertex: G.VertexDescriptor, limit: Double)],
            excluding excluded: G.VertexDescriptor,
            hopLimit: Int,
            in graph: G,
            contracting contracted: [G.VertexDescriptor] = []
        ) -> Set<G.VertexDescriptor> {
            typealias Hierarchy = ContractionHierarchy<G, Nonnegative<Double>>
            var preparation = Hierarchy.Preparation(input: .init(graph: graph, weight: .nonnegative(.property(\.weight))))
            for vertex in contracted { preparation.contract(vertex) }
            let isWitnessed = preparation.witnessSearch(
                from: preparation.index(of: source),
                to: targets.map { (preparation.index(of: $0.vertex), $0.limit) },
                excluding: preparation.index(of: excluded),
                maxCost: targets.map(\.limit).max() ?? 0,
                hopLimit: hopLimit
            )
            return Set(zip(targets, isWitnessed).filter(\.1).map(\.0.vertex))
        }

        @Test func witnessSearchIgnoresTheExcludedVertexAndCostlierRoutes() {
            // Graph: A→B (1), B→C (1), A→C (3)
            var g = G()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            g.addEdge(from: b, to: a) { $0.weight = 1.0 }
            g.addEdge(from: b, to: c) { $0.weight = 1.0 }
            g.addEdge(from: c, to: b) { $0.weight = 1.0 }
            g.addEdge(from: a, to: c) { $0.weight = 3.0 }
            g.addEdge(from: c, to: a) { $0.weight = 3.0 }

            // A→B→C costs 2 but B is excluded. The direct edge costs 3.
            #expect(witnessed(from: a, to: [(c, 2)], excluding: b, hopLimit: 5, in: g).isEmpty)
            #expect(witnessed(from: a, to: [(c, 3)], excluding: b, hopLimit: 5, in: g) == [c])
        }

        @Test(arguments: [2, 3])
        func witnessSearchRetainsCostlierPrefixesWithHopsLeft(hopLimit: Int) {
            var graph = G()
            let v = (0 ..< 5).map { _ in graph.addVertex() }
            for (a, b, cost) in [(0, 1, 0.0), (1, 2, 0), (0, 2, 2), (2, 3, 1)] {
                graph.addEdge(from: v[a], to: v[b]) { $0.weight = cost }
            }
            // The free route to 2 takes two hops, so only a third one lets it continue to 3.
            // With two hops, just the direct edge to 2 can continue, and it costs more.
            func reaches(_ limit: Double) -> Bool {
                witnessed(from: v[0], to: [(v[2], 0), (v[3], limit)], excluding: v[4], hopLimit: hopLimit, in: graph).contains(v[3])
            }
            #expect(witnessed(from: v[0], to: [(v[2], 0)], excluding: v[4], hopLimit: hopLimit, in: graph) == [v[2]])
            #expect(reaches(3))
            #expect(reaches(2.5) == (hopLimit == 3))
            #expect(!reaches(0.5))
        }

        @Test func witnessSearchRespectsHopLimit() {
            // A→B→C→D→E. Each route needs a hop for every edge.
            var g = G()
            let v = (0 ..< 6).map { _ in g.addVertex() }
            for i in 0 ..< 4 { g.addEdge(from: v[i], to: v[i + 1]) { $0.weight = 1.0 } }
            for hopLimit in 1 ... 5 {
                let targets = (1 ... 4).map { (vertex: v[$0], limit: 100.0) }
                let expected = Set(v[1 ... 4].prefix(hopLimit))
                #expect(witnessed(from: v[0], to: targets, excluding: v[5], hopLimit: hopLimit, in: g) == expected)
            }
        }

        @Test func witnessSearchKeepsTheLimitOfEachTarget() {
            // Reaching the farthest target first must not cut off the nearer ones.
            var g = G()
            let v = (0 ..< 5).map { _ in g.addVertex() }
            for (a, b, cost) in [(0, 1, 9.0), (0, 2, 1), (2, 3, 1), (3, 1, 1), (3, 4, 5)] {
                g.addEdge(from: v[a], to: v[b]) { $0.weight = cost }
            }
            func reached(_ limits: [Double]) -> Set<G.VertexDescriptor> {
                let targets = [(v[1], limits[0]), (v[3], limits[1])]
                return witnessed(from: v[0], to: targets, excluding: v[4], hopLimit: 5, in: g)
            }
            #expect(reached([9, 2]) == [v[1], v[3]])
            #expect(reached([9, 1]) == [v[1]])
            #expect(reached([3, 2]) == [v[1], v[3]])
            #expect(reached([2, 2]) == [v[3]])
        }

        @Test func witnessSearchUsesShortcuts() {
            // A→B→C costs 2 and A→D→C costs 4. Contracting B leaves the shortcut A→C (2).
            var g = G()
            let v = (0 ..< 4).map { _ in g.addVertex() }
            for (a, b, cost) in [(0, 1, 1.0), (1, 2, 1), (0, 3, 2), (3, 2, 2)] {
                g.addEdge(from: v[a], to: v[b]) { $0.weight = cost }
            }
            #expect(witnessed(from: v[0], to: [(v[2], 2)], excluding: v[3], hopLimit: 1, in: g).isEmpty)
            #expect(witnessed(from: v[0], to: [(v[2], 2)], excluding: v[3], hopLimit: 1, in: g, contracting: [v[1]]) == [v[2]])
        }

        // MARK: - Preprocessing Helpers

        @Test func contractVertexAddsCorrectShortcuts() {
            // Linear: A↔B↔C (weights 1, 2). Contracting B should add A→C (3) and C→A (3).
            let (g, a, b, c) = makeLinearGraph()

            typealias Hierarchy = ContractionHierarchy<G, Nonnegative<Double>>
            let input = Hierarchy.Input(graph: g, weight: .nonnegative(.property(\.weight)))
            var preparation = Hierarchy.Preparation(input: input)
            let importance = preparation.evaluateContraction(of: b)
            let retry = preparation.contract(b, ifImportanceAtMost: importance)
            #expect(retry == nil)
            let shortcutLookup = preparation.shortcutLookup
            #expect(importance == shortcutLookup.count - 4)

            // Should add A→C (weight 3, via B) and C→A (weight 3, via B)
            #expect(shortcutLookup[Pair(a, c)]?.weight == 3.0)
            #expect(shortcutLookup[Pair(a, c)]?.via == b)
            #expect(shortcutLookup[Pair(c, a)]?.weight == 3.0)
            #expect(shortcutLookup[Pair(c, a)]?.via == b)
        }

        @Test func deferredContractionDoesNotPublishShortcuts() throws {
            let (g, a, b, c) = makeLinearGraph()
            typealias Hierarchy = ContractionHierarchy<G, Nonnegative<Double>>
            let input = Hierarchy.Input(graph: g, weight: .nonnegative(.property(\.weight)))
            var preparation = Hierarchy.Preparation(input: input)
            let entry = preparation.contract(b, ifImportanceAtMost: -3)
            let deferred = try #require(entry)
            #expect(deferred.vertex == b)
            #expect(deferred.importance == -2)
            #expect(preparation.vertexLevel.isEmpty)
            #expect(preparation.shortcutLookup.isEmpty)
            #expect(preparation.shortcuts.isEmpty)
            #expect(preparation.shortcutsByTarget.isEmpty)

            // Contract an endpoint before retrying. Neither old candidate is still needed.
            preparation.contract(a)
            let retry = preparation.contract(b, ifImportanceAtMost: deferred.importance)
            #expect(retry == nil)
            #expect(preparation.vertexLevel == [a: 0, b: 1])
            #expect(preparation.shortcuts[c] == nil)
            #expect(preparation.shortcutLookup.isEmpty)
        }

        @Test func contractVertexSkipsWitnessedPairs() {
            // Triangle: A→B (4), B→C (1), A→C (2).
            // Contracting B: potential shortcut A→C via B costs 5. But direct A→C = 2 < 5 → witness found.
            let (g, a, b, c) = makeTriangleGraph()

            typealias Hierarchy = ContractionHierarchy<G, Nonnegative<Double>>
            let input = Hierarchy.Input(graph: g, weight: .nonnegative(.property(\.weight)))
            var preparation = Hierarchy.Preparation(input: input)
            preparation.contract(b)
            let shortcutLookup = preparation.shortcutLookup

            // A→C and C→A already have direct edges cheaper than through B — no shortcuts needed
            #expect(shortcutLookup[Pair(a, c)] == nil)
            #expect(shortcutLookup[Pair(c, a)] == nil)
        }

        // MARK: - All-pairs queries and snapshot restoration

        enum Fixture: CaseIterable {
            case line, triangle, oneWay, network, parallel

            // Each row gives the shortest distances from one source in insertion order.
            var distances: [[Double?]] {
                switch self {
                    case .line: [[0, 1, 3], [1, 0, 2], [3, 2, 0]]
                    case .triangle: [[0, 3, 2], [3, 0, 1], [2, 1, 0]]
                    case .oneWay: [[0, 1], [nil, 0]]
                    case .network:
                        [
                            [0, 2, 5, 6, 8],
                            [2, 0, 3, 4, 6],
                            [5, 3, 0, 1, 3],
                            [6, 4, 1, 0, 2],
                            [8, 6, 3, 2, 0],
                        ]
                    case .parallel:
                        [
                            [0, 0, 1, 2, nil],
                            [nil, 0, 1, 2, nil],
                            [nil, nil, 0, 1, nil],
                            [nil, nil, nil, 0, nil],
                            [nil, nil, nil, nil, 0],
                        ]
                }
            }
        }

        private func makeGraph(_ fixture: Fixture) -> G {
            let links: [(Int, Int, Double)]
            switch fixture {
                case .line: return makeLinearGraph().graph
                case .triangle: return makeTriangleGraph().graph
                case .oneWay: links = [(0, 1, 1)]
                case .network:
                    links = [(0, 1, 2), (1, 2, 3), (2, 3, 1), (0, 3, 8), (3, 4, 2), (1, 4, 7)]
                case .parallel:
                    // Two tied routes to vertex 3 and an isolated vertex 4.
                    links = [(0, 1, 4), (0, 1, 0), (1, 2, 1), (1, 3, 2), (2, 3, 1)]
            }
            var graph = G()
            let vertices = fixture.distances.indices.map { _ in graph.addVertex() }
            for (i, j, cost) in links {
                graph.addEdge(from: vertices[i], to: vertices[j]) { $0.weight = cost }
                if fixture == .network {
                    graph.addEdge(from: vertices[j], to: vertices[i]) { $0.weight = cost }
                }
            }
            return graph
        }

        @Test(arguments: Fixture.allCases)
        func allPairs(fixture: Fixture) throws {
            let graph = makeGraph(fixture)
            let vertices = Array(graph.vertices())
            let distances = fixture.distances
            let weight = CostDefinition<G, Nonnegative<Double>>.nonnegative(.property(\.weight))
            let strategy = ContractionHierarchyShortestPath(weight: weight)
            let order = fixture == .line ? [1, 0, 2] : Array(vertices.indices.reversed())
            let ranks = Dictionary(uniqueKeysWithValues: zip(vertices, order))
            let automatic = graph.contractionHierarchy(weight: weight)
            let ranked = ContractionHierarchy.prepare(graph: graph, weight: weight, vertexRank: { ranks[$0, default: .max] })
            #expect(ranked.vertexLevel == ranks)
            if fixture == .line || fixture == .triangle {
                // Contracting the middle vertex first forces a cost-three shortcut.
                let (middle, end) = fixture == .line ? (1, 2) : (2, 1)
                let shortcut = try #require(ranked.shortcutLookup[Pair(vertices[0], vertices[end])])
                #expect(shortcut.weight == 3)
                #expect(shortcut.via == vertices[middle])
            }

            typealias Hierarchy = ContractionHierarchy<G, Nonnegative<Double>>
            var queries: [(String, Hierarchy)] = []
            for (name, prepared) in [("automatic", automatic), ("ranked", ranked)] {
                #expect(Set(prepared.vertexLevel.keys) == Set(vertices))
                #expect(Set(prepared.vertexLevel.values).count == vertices.count)
                let data = try JSONEncoder().encode(prepared.snapshot())
                let snapshot = try JSONDecoder().decode(ContractionHierarchySnapshot<G.VertexDescriptor, Double>.self, from: data)
                let restored = ContractionHierarchy.restore(from: snapshot, graph: graph, weight: weight)
                #expect(restored.vertexLevel == prepared.vertexLevel)
                #expect(restored.shortcutLookup.count == prepared.shortcutLookup.count)
                for (pair, shortcut) in prepared.shortcutLookup {
                    let copy = try #require(restored.shortcutLookup[pair])
                    #expect(copy.via == shortcut.via)
                    #expect(copy.weight == shortcut.weight)
                }
                queries.append((name, prepared))
                queries.append(("restored " + name, restored))
            }

            for (i, source) in vertices.enumerated() {
                for (j, destination) in vertices.enumerated() {
                    let expected = distances[i][j]
                    func verify(_ path: GraphPath<G.VertexDescriptor, G.EdgeDescriptor>?, _ method: String) throws {
                        let context = "\(method), \(i) → \(j)"
                        guard let expected else {
                            #expect(path == nil, "\(context)")
                            return
                        }
                        let route = try #require(path, "\(context)")
                        #expect(route.source == source && route.destination == destination, "\(context)")
                        #expect(route.vertices.first == source && route.vertices.last == destination, "\(context)")
                        try #require(route.vertices.count == route.edges.count + 1, "\(context)")
                        if i == j { #expect(route.edges.isEmpty, "\(context)") }
                        var cost = 0.0
                        for (index, edge) in route.edges.enumerated() {
                            #expect(graph.source(of: edge) == route.vertices[index], "\(context)")
                            #expect(graph.destination(of: edge) == route.vertices[index + 1], "\(context)")
                            cost += graph[edge].weight
                        }
                        #expect(cost == expected, "\(context)")
                    }
                    try verify(graph.shortestPath(from: source, to: destination, using: .dijkstra(weight: weight)), "Dijkstra")
                    try verify(graph.shortestPath(from: source, to: destination, using: strategy), "strategy")
                    for (name, hierarchy) in queries {
                        #expect(hierarchy.shortestDistance(from: source, to: destination) == expected, "\(name), \(i) → \(j)")
                        try verify(hierarchy.shortestPath(from: source, to: destination), "\(name)")
                    }
                }
            }
        }
    }
#endif
