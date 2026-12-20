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

        @Test func witnessSearchFindsDirectPathWitness() {
            // Graph: A→B (1), B→C (1), A→C (3)
            // Witness search from A to C excluding B, maxCost=2
            // Path A→B→C costs 2 but B is excluded.
            // Direct A→C costs 3 > maxCost=2, so no witness within cost 2.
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

            let result = ContractionHierarchy<G, Nonnegative<Double>>.witnessSearch(
                from: a,
                to: [c],
                excluding: b,
                maxCost: 2.0,
                hopLimit: 5,
                in: .init(graph: g, weight: .nonnegative(.property(\.weight))),
                additionalEdges: [:]
            )
            #expect(result[c] == nil)  // no witness within cost 2
        }

        @Test func witnessSearchFindsWitnessAtExactCost() {
            var g = G()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            g.addEdge(from: b, to: c) { $0.weight = 1.0 }
            g.addEdge(from: a, to: c) { $0.weight = 3.0 }

            // With maxCost=3.0: direct A→C (cost 3) is a witness
            let result = ContractionHierarchy<G, Nonnegative<Double>>.witnessSearch(
                from: a,
                to: [c],
                excluding: b,
                maxCost: 3.0,
                hopLimit: 5,
                in: .init(graph: g, weight: .nonnegative(.property(\.weight))),
                additionalEdges: [:]
            )
            #expect(result[c] == 3.0)
        }

        @Test func witnessSearchRetainsCostlierPrefixesWithHopsLeft() {
            var graph = G()
            let v = (0 ..< 5).map { _ in graph.addVertex() }
            for (a, b, cost) in [(0, 1, 0.0), (1, 2, 0), (0, 2, 2), (2, 3, 1)] {
                graph.addEdge(from: v[a], to: v[b]) { $0.weight = cost }
            }
            // The free route to 2 uses both hops. Only the direct edge can continue to 3.
            let costs = ContractionHierarchy<G, Nonnegative<Double>>.witnessSearch(
                from: v[0],
                to: [v[2], v[3]],
                excluding: v[4],
                maxCost: 3,
                hopLimit: 2,
                in: .init(graph: graph, weight: .nonnegative(.property(\.weight))),
                additionalEdges: [:]
            )
            #expect(costs[v[2]] == 0)
            #expect(costs[v[3]] == 3)
        }

        @Test func witnessSearchRespectsHopLimit() {
            // A→B→C→D with weights 1,1,1 and hop limit 1
            var g = G()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            let d = g.addVertex()
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            g.addEdge(from: b, to: c) { $0.weight = 1.0 }
            g.addEdge(from: c, to: d) { $0.weight = 1.0 }

            // With hop limit 1, cannot reach C from A in one hop (B is excluded, no direct A→C edge)
            let result = ContractionHierarchy<G, Nonnegative<Double>>.witnessSearch(
                from: a,
                to: [c],
                excluding: b,
                maxCost: 100.0,
                hopLimit: 1,
                in: .init(graph: g, weight: .nonnegative(.property(\.weight))),
                additionalEdges: [:]
            )
            #expect(result[c] == nil)
        }

        @Test func witnessSearchUsesAdditionalShortcuts() {
            // A→B (1), B→C (1). No direct A→C edge.
            // Add shortcut A→C (2) as an additional edge.
            // Witness from A to C excluding B with maxCost=2: shortcut A→C (cost 2) is a witness.
            var g = G()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            g.addEdge(from: b, to: c) { $0.weight = 1.0 }

            let fakeShortcut = ContractionHierarchy<G, Nonnegative<Double>>.Shortcut(target: c, weight: 2.0, via: b)
            let result = ContractionHierarchy<G, Nonnegative<Double>>.witnessSearch(
                from: a,
                to: [c],
                excluding: b,
                maxCost: 2.0,
                hopLimit: 5,
                in: .init(graph: g, weight: .nonnegative(.property(\.weight))),
                additionalEdges: [a: [fakeShortcut]]
            )
            #expect(result[c] == 2.0)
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

        // MARK: - Preprocessing

        @Test func preprocessingContractsAllVertices() {
            let (g, a, b, c) = makeLinearGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            // All vertices must be assigned a level
            #expect(ch.vertexLevel[a] != nil)
            #expect(ch.vertexLevel[b] != nil)
            #expect(ch.vertexLevel[c] != nil)
            // All three levels must be distinct
            let levels = [ch.vertexLevel[a]!, ch.vertexLevel[b]!, ch.vertexLevel[c]!]
            #expect(Set(levels).count == 3)
        }

        @Test func preprocessingAutoOrderAssignsDistinctLevels() {
            // Auto-order preprocessing must assign a unique contraction level to every vertex.
            // Shortcut correctness is verified end-to-end in the integration tests.
            let (g, a, b, c) = makeLinearGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            let levels = [ch.vertexLevel[a], ch.vertexLevel[b], ch.vertexLevel[c]].compactMap { $0 }
            #expect(levels.count == 3)
            #expect(Set(levels).count == 3)  // all distinct
        }

        @Test func preprocessingWithUserRankOrder() {
            // Force B to be contracted first (rank 0), then A (rank 1), then C (rank 2)
            let (g, a, b, c) = makeLinearGraph()
            let ranks: [G.VertexDescriptor: Int] = [b: 0, a: 1, c: 2]
            let ch = ContractionHierarchy.prepare(
                graph: g,
                weight: .nonnegative(.property(\.weight)),
                vertexRank: { ranks[$0, default: 0] }
            )
            // B has the lowest rank so it must have the lowest level
            #expect(ch.vertexLevel[b]! < ch.vertexLevel[a]!)
            #expect(ch.vertexLevel[b]! < ch.vertexLevel[c]!)
        }

        @Test func preprocessingTriangleShortcutAdded() {
            // Triangle A↔B=4, A↔C=2, B↔C=1.
            // Force C to be contracted first. Potential shortcut A→B via C costs 3 < direct A→B=4 → shortcut needed.
            let (g, a, b, _) = makeTriangleGraph()
            let c = g.findVertex(labeled: "C")!
            let ranks: [G.VertexDescriptor: Int] = [c: 0, a: 1, b: 2]
            let ch = ContractionHierarchy.prepare(
                graph: g,
                weight: .nonnegative(.property(\.weight)),
                vertexRank: { ranks[$0, default: 0] }
            )
            // Shortcut A→B via C should be added (cost 3 < direct 4)
            let sc = ch.shortcutLookup[Pair(a, b)]
            #expect(sc?.weight == 3.0)
        }
        // MARK: - Query

        @Test func queryReturnsNilForUnreachableDestination() {
            // A→B (no edge back), query B→A should return nil
            var g = G()
            let a = g.addVertex { $0.label = "A" }
            let b = g.addVertex { $0.label = "B" }
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            #expect(ch.shortestPath(from: b, to: a) == nil)
        }

        @Test func queryReturnsTrivialPathForSameVertex() {
            let (g, a, _, _) = makeLinearGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            let path = ch.shortestPath(from: a, to: a)
            #expect(path?.edges.isEmpty == true)
            #expect(path?.vertices == [a])
        }

        @Test func queryMatchesDijkstraCostLinear() {
            let (g, a, _, c) = makeLinearGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            let chPath = ch.shortestPath(from: a, to: c)
            let dijkPath = g.shortestPath(from: a, to: c, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            #expect(chPath != nil)
            #expect(dijkPath != nil)
            // Both should find cost 3 (A→B→C = 1+2)
            let chCost = chPath!.edges.reduce(0.0) { $0 + g[$1].weight }
            let dijkCost = dijkPath!.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(chCost == dijkCost)
            #expect(chCost == 3.0)
        }

        @Test func queryMatchesDijkstraCostTriangle() {
            // Triangle A↔B=4, A↔C=2, B↔C=1. Shortest A→B = A→C→B = 3.
            let (g, a, b, _) = makeTriangleGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            let chPath = ch.shortestPath(from: a, to: b)
            let dijkPath = g.shortestPath(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            #expect(chPath != nil)
            let chCost = chPath!.edges.reduce(0.0) { $0 + g[$1].weight }
            let dijkCost = dijkPath!.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(chCost == dijkCost)
            #expect(chCost == 3.0)
        }

        // MARK: - Path Unpacking

        @Test func unpackedPathUsesOnlyOriginalEdges() {
            // Ensure shortcuts are fully expanded and returned path edges exist in the original graph
            let (g, a, _, c) = makeLinearGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            let path = ch.shortestPath(from: a, to: c)
            #expect(path != nil)
            // Every edge in the path must be a real edge in the original graph
            for edge in path!.edges {
                let src = g.source(of: edge)
                let dst = g.destination(of: edge)
                #expect(src != nil)
                #expect(dst != nil)
            }
        }

        @Test func unpackedPathVerticesAreConnected() {
            let (g, a, _, c) = makeLinearGraph()
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            let path = ch.shortestPath(from: a, to: c)!
            #expect(path.source == a)
            #expect(path.destination == c)
            // Consecutive vertices must be connected by the corresponding edge
            for i in 0 ..< path.edges.count {
                let edgeSrc = g.source(of: path.edges[i])
                let edgeDst = g.destination(of: path.edges[i])
                #expect(edgeSrc == path.vertices[i])
                #expect(edgeDst == path.vertices[i + 1])
            }
        }

        // MARK: - Persistence

        @Test func snapshotRoundtripsVertexLevels() throws {
            let (g, a, b, c) = makeLinearGraph()
            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))

            let snapshot = ch.snapshot()
            let data = try JSONEncoder().encode(snapshot)
            let decoded = try JSONDecoder().decode(
                ContractionHierarchySnapshot<G.VertexDescriptor, Double>.self,
                from: data
            )
            let ch2 = ContractionHierarchy<G, Nonnegative<Double>>.restore(from: decoded, graph: g, weight: .nonnegative(.property(\.weight)))

            #expect(ch2.vertexLevel[a] == ch.vertexLevel[a])
            #expect(ch2.vertexLevel[b] == ch.vertexLevel[b])
            #expect(ch2.vertexLevel[c] == ch.vertexLevel[c])
        }

        @Test func restoredHierarchyQueriesCorrectly() throws {
            let (g, a, _, c) = makeLinearGraph()
            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))

            let data = try JSONEncoder().encode(ch.snapshot())
            let decoded = try JSONDecoder().decode(
                ContractionHierarchySnapshot<G.VertexDescriptor, Double>.self,
                from: data
            )
            let ch2 = ContractionHierarchy<G, Nonnegative<Double>>.restore(from: decoded, graph: g, weight: .nonnegative(.property(\.weight)))

            let path = ch2.shortestPath(from: a, to: c)
            let cost = path?.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(cost == 3.0)
        }

        @Test func snapshotPreservesShortcutCount() throws {
            let (g, a, b, _) = makeLinearGraph()
            let ranks: [G.VertexDescriptor: Int] = [b: 0, a: 1]
            let ch = g.contractionHierarchy(
                weight: .nonnegative(.property(\.weight)),
                vertexRank: { ranks[$0, default: 2] }
            )
            let snapshot = ch.snapshot()
            let data = try JSONEncoder().encode(snapshot)
            let decoded = try JSONDecoder().decode(
                ContractionHierarchySnapshot<G.VertexDescriptor, Double>.self,
                from: data
            )
            let ch2 = ContractionHierarchy<G, Nonnegative<Double>>.restore(from: decoded, graph: g, weight: .nonnegative(.property(\.weight)))
            #expect(ch2.shortcutLookup.count == ch.shortcutLookup.count)
        }

        // MARK: - Convenience API + Integration

        @Test func convenienceAPIMatchesDijkstra() {
            let (g, a, _, c) = makeLinearGraph()
            // Use graph.contractionHierarchy(weight:) convenience method
            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))
            let chPath = ch.shortestPath(from: a, to: c)
            let dijkPath = g.shortestPath(from: a, to: c, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            #expect(chPath?.edges.count == dijkPath?.edges.count)
            let chCost = chPath!.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(chCost == 3.0)
        }

        @Test func integrationCHvsAllDijkstraPairs() {
            // Build a 5-vertex graph and verify CH matches Dijkstra for all pairs
            var g = G()
            let v0 = g.addVertex { $0.label = "0" }
            let v1 = g.addVertex { $0.label = "1" }
            let v2 = g.addVertex { $0.label = "2" }
            let v3 = g.addVertex { $0.label = "3" }
            let v4 = g.addVertex { $0.label = "4" }
            let edgeDefs: [(G.VertexDescriptor, G.VertexDescriptor, Double)] = [
                (v0, v1, 2.0), (v1, v0, 2.0),
                (v1, v2, 3.0), (v2, v1, 3.0),
                (v2, v3, 1.0), (v3, v2, 1.0),
                (v0, v3, 8.0), (v3, v0, 8.0),
                (v3, v4, 2.0), (v4, v3, 2.0),
                (v1, v4, 7.0), (v4, v1, 7.0),
            ]
            for (u, w, wt) in edgeDefs {
                g.addEdge(from: u, to: w) { $0.weight = wt }
            }

            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))
            let verts = [v0, v1, v2, v3, v4]

            for src in verts {
                for dst in verts where dst != src {
                    let chPath = ch.shortestPath(from: src, to: dst)
                    let dijkPath = g.shortestPath(from: src, to: dst, using: .dijkstra(weight: .nonnegative(.property(\.weight))))

                    if dijkPath == nil {
                        #expect(chPath == nil)
                    } else {
                        #expect(chPath != nil)
                        let chCost = chPath!.edges.reduce(0.0) { $0 + g[$1].weight }
                        let dijkCost = dijkPath!.edges.reduce(0.0) { $0 + g[$1].weight }
                        #expect(chCost == dijkCost)
                    }
                }
            }
        }
        // MARK: - Distance-Only Query

        @Test func shortestDistanceMatchesDijkstraCost() {
            let (g, a, _, c) = makeLinearGraph()
            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))
            let dist = ch.shortestDistance(from: a, to: c)
            let dijkPath = g.shortestPath(from: a, to: c, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            let dijkCost = dijkPath?.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(dist == dijkCost)
            #expect(dist == 3.0)
        }

        @Test func shortestDistanceReturnsZeroForSameVertex() {
            let (g, a, _, _) = makeLinearGraph()
            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))
            #expect(ch.shortestDistance(from: a, to: a) == 0.0)
        }

        @Test func shortestDistanceReturnsNilWhenUnreachable() {
            var g = G()
            let a = g.addVertex { $0.label = "A" }
            let b = g.addVertex { $0.label = "B" }
            g.addEdge(from: a, to: b) { $0.weight = 1.0 }
            let ch = ContractionHierarchy.prepare(graph: g, weight: .nonnegative(.property(\.weight)))
            #expect(ch.shortestDistance(from: b, to: a) == nil)
        }

        @Test func shortestDistanceMatchesAllPairsDijkstra() {
            var g = G()
            let v0 = g.addVertex { $0.label = "0" }
            let v1 = g.addVertex { $0.label = "1" }
            let v2 = g.addVertex { $0.label = "2" }
            let v3 = g.addVertex { $0.label = "3" }
            let v4 = g.addVertex { $0.label = "4" }
            let edgeDefs: [(G.VertexDescriptor, G.VertexDescriptor, Double)] = [
                (v0, v1, 2.0), (v1, v0, 2.0),
                (v1, v2, 3.0), (v2, v1, 3.0),
                (v2, v3, 1.0), (v3, v2, 1.0),
                (v0, v3, 8.0), (v3, v0, 8.0),
                (v3, v4, 2.0), (v4, v3, 2.0),
                (v1, v4, 7.0), (v4, v1, 7.0),
            ]
            for (u, w, wt) in edgeDefs { g.addEdge(from: u, to: w) { $0.weight = wt } }

            let ch = g.contractionHierarchy(weight: .nonnegative(.property(\.weight)))
            let verts = [v0, v1, v2, v3, v4]

            for src in verts {
                for dst in verts where dst != src {
                    let dist = ch.shortestDistance(from: src, to: dst)
                    let path = g.shortestPath(from: src, to: dst, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
                    let dijkCost = path?.edges.reduce(0.0) { $0 + g[$1].weight }
                    #expect(dist == dijkCost)
                }
            }
        }

        // MARK: - ShortestPathAlgorithm Conformance

        @Test func strategyIntegratesWithShortestPathAPI() {
            // Drop-in replacement for .dijkstra at the call site
            let (g, a, _, c) = makeLinearGraph()
            let path = g.contractionHierarchy(weight: .nonnegative(.property(\.weight))).shortestPath(from: a, to: c)
            let cost = path?.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(cost == 3.0)
        }

        @Test func strategyMatchesDijkstraOnTriangle() {
            let (g, a, b, _) = makeTriangleGraph()
            let chPath = g.contractionHierarchy(weight: .nonnegative(.property(\.weight))).shortestPath(from: a, to: b)
            let dijkPath = g.shortestPath(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            let chCost = chPath?.edges.reduce(0.0) { $0 + g[$1].weight }
            let dijkCost = dijkPath?.edges.reduce(0.0) { $0 + g[$1].weight }
            #expect(chCost == dijkCost)
        }

        @Test func preparedHierarchySupportsRepeatedQueries() {
            let (graph, a, b, c) = makeLinearGraph()
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.property(\.weight)))
            #expect(hierarchy.shortestPath(from: a, to: c)?.vertices == [a, b, c])
            #expect(hierarchy.shortestDistance(from: a, to: c) == 3)
            #expect(hierarchy.shortestPath(from: b, to: c)?.vertices == [b, c])
        }
    }
#endif
