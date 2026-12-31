#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Foundation
    import Graphs
    import Testing

    struct HierarchyInputTests {
        // Descriptors need no hashing or serialization. Both parallel edges
        // must still be distinguishable after unpacking a nested shortcut.
        private struct Edge {
            let id: Int
        }

        private final class Input: BidirectionalGraph, VertexListGraph {
            let arcs = [(0, 1, 5), (0, 1, 1), (1, 2, 0), (2, 3, 2), (0, 3, 9)]
            var listing = [0, 1, 2, 3, 4]
            var outgoing: [Int] = []
            var incoming: [Int] = []
            var costs: [Int] = []
            var endpoints = 0

            var vertexCount: Int { 5 }
            func vertices() -> [Int] {
                defer { listing = [] }
                return listing
            }

            func outgoingEdges(of v: Int) -> [Edge] {
                defer { outgoing.append(v) }
                guard !outgoing.contains(v) else { return [] }
                return arcs.indices.filter { arcs[$0].0 == v }.map(Edge.init)
            }

            func incomingEdges(of v: Int) -> [Edge] {
                defer { incoming.append(v) }
                guard !incoming.contains(v) else { return [] }
                return arcs.indices.filter { arcs[$0].1 == v }.map(Edge.init)
            }

            func source(of edge: Edge) -> Int? {
                endpoints += 1
                return arcs[edge.id].0
            }

            func destination(of edge: Edge) -> Int? {
                endpoints += 1
                return arcs[edge.id].1
            }
        }

        private let weight = CostDefinition<Input, UInt> { edge, graph in
            graph.costs.append(edge.id)
            return UInt(graph.arcs[edge.id].2)
        }

        @Test func outgoingRowsSupplyBothSearchDirections() throws {
            var reads: [Int] = []
            let departures = LazyIncidenceGraph { (stop: Int) -> [Int] in
                reads.append(stop)
                return stop < 3 ? [stop + 1] : []
            }.withVertices(0 ... 4)

            let index = departures.contractionHierarchy(weight: .unit, vertexRank: { $0 == 1 ? 0 : 1 })
            let data = try JSONEncoder().encode(index.snapshot())
            let saved = try JSONDecoder().decode(ContractionHierarchySnapshot<Int, UInt>.self, from: data)
            #expect(saved.shortcuts.contains { $0.source == 0 && $0.via == 1 && $0.target == 2 })
            #expect(reads.sorted() == Array(0 ... 4))

            reads = []
            let restored = ContractionHierarchy.restore(from: saved, graph: departures, weight: .unit)
            for routes in [index, restored] {
                #expect(routes.shortestPath(from: 0, to: 3)?.vertices == [0, 1, 2, 3])
                #expect(routes.shortestDistance(from: 0, to: 3) == 3)
                #expect(routes.shortestDistance(from: 3, to: 0) == nil)
                #expect(routes.shortestDistance(from: 0, to: 4) == nil)
            }
            #expect(reads.sorted() == Array(0 ... 4))

            reads = []
            let path = departures.shortestPath(from: 0, to: 3, using: ContractionHierarchyShortestPath(weight: .unit))
            #expect(path?.vertices == [0, 1, 2, 3])
            #expect(reads.sorted() == Array(0 ... 4))
        }

        @Test func roundedQueriesReuseCapturedParallelEdges() {
            let input = Input()
            let prefix = Float(1 << 24)
            let costs: [Float] = [prefix + 4, prefix, 1, 1, prefix + 2]
            let weight = CostDefinition<Input, Nonnegative<Float>> { edge, graph in
                graph.costs.append(edge.id)
                return Nonnegative(costs[edge.id])
            }
            let hierarchy = input.contractionHierarchy(weight: weight, vertexRank: { -$0 })
            let endpoints = input.endpoints
            for _ in 0 ..< 2 {
                #expect(hierarchy.shortestDistance(from: 0, to: 3) == prefix)
                #expect(hierarchy.shortestPath(from: 0, to: 3)?.edges.map(\.id) == [1, 2, 3])
            }
            #expect(input.endpoints == endpoints)
            #expect(input.outgoing.sorted() == Array(0 ... 4))
            #expect(input.incoming.isEmpty)
            #expect(input.costs.sorted() == Array(input.arcs.indices))
        }

        @Test func restoresShortcutsMissingFromSinglePassVersionTwoSnapshot() throws {
            // 0.11.0 prepared this graph in automatic order. Scoring consumed
            // the rows, so the snapshot saved no shortcuts through 2 and 1.
            let data = Data(
                """
                {"version":2,"shortcuts":[],"vertexLevels":[
                  {"level":1,"vertex":1},{"level":0,"vertex":2},{"level":3,"vertex":0},
                  {"level":2,"vertex":3},{"level":4,"vertex":4}
                ]}
                """.utf8
            )
            typealias Snapshot = ContractionHierarchySnapshot<Int, UInt>
            let old = try JSONDecoder().decode(Snapshot.self, from: data)
            let input = Input()
            let restored = ContractionHierarchy.restore(from: old, graph: input, weight: weight)
            let upgraded = try JSONDecoder().decode(Snapshot.self, from: JSONEncoder().encode(restored.snapshot()))
            let fresh = Input()
            let reloaded = ContractionHierarchy.restore(from: upgraded, graph: fresh, weight: weight)

            for (graph, index) in [(input, restored), (fresh, reloaded)] {
                let snapshot = index.snapshot()
                #expect(snapshot.vertexLevels.sorted { $0.level < $1.level }.map(\.vertex) == [2, 1, 3, 0, 4])
                #expect(index.shortestDistance(from: 0, to: 3) == 3)
                #expect(index.shortestPath(from: 0, to: 3)?.edges.map(\.id) == [1, 2, 3])
                #expect(index.shortestDistance(from: 4, to: 3) == nil)
                #expect(graph.outgoing.sorted() == Array(0 ... 4))
                #expect(graph.costs.sorted() == Array(graph.arcs.indices))
            }
        }

        @Test(arguments: [false, true])
        func cancellationStopsInputCallbacks(duringRanking: Bool) async {
            await Task {
                let input = Input()
                var priced: [Int] = []
                var ranked: [Int] = []
                let result = try? input.withTaskCancellation { graph in
                    graph.contractionHierarchy(
                        weight: .init { edge, _ in
                            priced.append(edge.id)
                            if !duringRanking { withUnsafeCurrentTask { $0?.cancel() } }
                            return UInt(1)
                        },
                        vertexRank: { vertex in
                            ranked.append(vertex)
                            withUnsafeCurrentTask { $0?.cancel() }
                            return vertex
                        }
                    )
                }
                #expect(result == nil)
                #expect(priced.sorted() == (duringRanking ? Array(input.arcs.indices) : [0]))
                #expect(input.outgoing == (duringRanking ? Array(0 ... 4) : [0]))
                #expect(ranked == (duringRanking ? [0] : []))
            }.value
        }

        @Test func restoresDisconnectedRowsAndParallelEdges() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 4)
                (0, 1, 2)
                (1, 1, 0)
                (2, 3, 5)
                (2, 2, 0)
                (4, 0, 1)
            }
            let prepared = graph.contractionHierarchy(weight: .value)
            let restored = ContractionHierarchy.restore(from: prepared.snapshot(), graph: graph, weight: .value)
            for index in [prepared, restored] {
                #expect(index.shortestDistance(from: 4, to: 1) == 3)
                #expect(index.shortestDistance(from: 2, to: 3) == 5)
                #expect(index.shortestPath(from: 1, to: 3) == nil)
                #expect(index.shortestPath(from: 3, to: 0) == nil)
            }
        }

        @Test(arguments: [false, true], [false, true])
        func preparedAndRestoredQueriesShareTheOriginalEdges(automatic: Bool, repeatedVertices: Bool) throws {
            let listing = repeatedVertices ? [0, 1, 2, 0, 1, 3, 4] : Array(0 ... 4)
            let input = Input()
            input.listing = listing
            var ranked: [Int] = []
            let order: ((Int) -> Int)? =
                automatic
                ? nil
                : { vertex in
                    ranked.append(vertex)
                    return [2, 0, 1, 3, 4][vertex]
                }
            let hierarchy = input.contractionHierarchy(weight: weight, vertexRank: order)
            #expect(ranked == (automatic ? [] : Array(0 ... 4)))
            let data = try JSONEncoder().encode(hierarchy.snapshot())
            let saved = try JSONDecoder().decode(ContractionHierarchySnapshot<Int, UInt>.self, from: data)
            let fresh = Input()
            fresh.listing = listing
            let restored = ContractionHierarchy.restore(from: saved, graph: fresh, weight: weight)

            for (graph, index) in [(input, hierarchy), (fresh, restored)] {
                #expect(index.snapshot().vertexLevels.map(\.level).sorted() == Array(0 ... 4))
                let endpoints = graph.endpoints
                for _ in 0 ..< 2 {
                    #expect(index.shortestDistance(from: 0, to: 3) == 3)
                    let path = index.shortestPath(from: 0, to: 3)
                    #expect(path?.vertices == [0, 1, 2, 3])
                    #expect(path?.edges.map(\.id) == [1, 2, 3])
                    #expect(index.shortestPath(from: 1, to: 3)?.edges.map(\.id) == [2, 3])
                    #expect(index.shortestDistance(from: 0, to: 4) == nil)
                }
                #expect(graph.endpoints == endpoints)
                #expect(graph.outgoing.sorted() == Array(0 ... 4))
                #expect(graph.incoming.isEmpty)
                #expect(graph.costs.sorted() == Array(graph.arcs.indices))
            }
        }
    }
#endif
