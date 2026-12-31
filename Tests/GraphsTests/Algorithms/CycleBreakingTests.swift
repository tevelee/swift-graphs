#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @testable import Graphs
    import Testing

    struct CycleBreakingTests {
        private func pairs(_ edges: [SimpleEdge<String>]) -> [String] { edges.map { "\($0.source)\($0.destination)" } }

        private final class Stream: IncidenceGraph, VertexListGraph {
            // DFS enters vertex 2 before vertex 1. Edge 2 leaves the cycle.
            let ends = [2, 1, 3, 0, 0, 1, 2]
            let rows = [[0], [1, 2, 3, 4], [5, 6], []]  // Edge 6 is a loop at 2.
            var listings = 0
            var opened: [Int] = []
            var vertexCount: Int { rows.count }

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((listings == 1 ? Array(rows.indices) : []).makeIterator())
            }

            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                defer { opened.append(vertex) }
                return AnyIterator((opened.contains(vertex) ? [] : rows[vertex]).makeIterator())
            }

            func outDegree(of vertex: Int) -> Int { rows[vertex].count }
            func source(of edge: Int) -> Int? { rows.firstIndex { $0.contains(edge) } }
            func destination(of edge: Int) -> Int? { ends[edge] }
        }

        @Test func aSinglePassPreservesListingOrderAndParallelEdges() {
            let graph = Stream()
            var costs: [Int] = []
            let cut = graph.edgesBreakingCycles(
                weight: CostDefinition<Stream, UInt> { edge, _ in
                    costs.append(edge)
                    return edge == 3 || edge == 4 ? 1 : 10
                }
            )
            #expect(graph.listings == 1)
            #expect(graph.opened == [0, 2, 1, 3])
            #expect(costs == [0, 3, 4, 5])
            #expect(cut == [1, 3, 4, 6])
            let remaining = InlineGraph(vertices: Array(graph.rows.indices)) { source in
                graph.rows[source].filter { !cut.contains($0) }.map { graph.ends[$0] }
            }
            #expect(remaining.topologicalSort().isValid)
            #expect(Stream().edgesBreakingCycles().count == 3)
        }

        @Test func cancellationStopsBeforeTheNextStoredCost() async {
            let reads = await Task {
                let graph = Stream()
                var count = 0
                _ = try? graph.withTaskCancellation { view in
                    view.edgesBreakingCycles(
                        weight: CostDefinition<CancellableGraphView<Stream>, UInt> { _, _ in
                            count += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 1
                        }
                    )
                }
                return count
            }.value
            #expect(reads == 1)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
            @Test func oneEdgeBreaksALargeSparseCycle() throws {
                // A flattened endpoint pair can exceed Int.max on a 32-bit platform.
                let ring = CycleGraph(vertexCount: 50_000)
                let cut = ring.edgesBreakingCycles()
                let edge = try #require(cut.first)
                #expect(cut.count == 1)
                #expect(ring.edges().contains(edge))
            }
        #endif

        @Test func anAcyclicGraphNeedsNoCut() {
            #expect(InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "C")]).edgesBreakingCycles().isEmpty)
            #expect(InlineGraph<String, SimpleEdge<String>>().edgesBreakingCycles().isEmpty)
        }

        /// Both cycles share the edge from A to B, so one cut is enough.
        @Test func oneCutCanBreakSeveralCycles() {
            let modules = InlineGraph(edges: [("A", "B"), ("B", "C"), ("C", "A"), ("B", "D"), ("D", "A")])
            #expect(pairs(modules.edgesBreakingCycles()) == ["AB"])
        }

        @Test func loopsAndParallelEdgesAreAllCut() {
            let modules = InlineGraph(edges: [("A", "A"), ("A", "B"), ("A", "B"), ("B", "A"), ("C", "C")])
            #expect(pairs(modules.edgesBreakingCycles()).sorted() == ["AA", "BA", "CC"])
            let busy = InlineGraph(edges: [("A", "B"), ("B", "A"), ("B", "A"), ("B", "A")])
            #expect(pairs(busy.edgesBreakingCycles()) == ["AB"])
        }

        @Test func cheapEdgesAreCutFirst() {
            let imports = WeightedGraph<String, UInt>(edges: [("App", "Feed", 9), ("Feed", "Core", 4), ("Core", "App", 6), ("Core", "Feed", 1)])
            let cut = imports.edgesBreakingCycles(weight: .value)
            #expect(cut.map { "\($0.source) → \($0.destination)" } == ["Feed → Core"])
            #expect(cut.reduce(0) { $0 + imports[$1] } == 4)
        }

        @Test func aFilterRemovesTheCuts() throws {
            let modules = KeyedGraph<Int, NoValue, Int>(edges: [(1, 2, 10), (2, 3, 20), (3, 1, 30), (3, 4, 40)])
            let cut = Set(modules.edgesBreakingCycles())
            let clean = modules.filterEdges { !cut.contains($0) }
            #expect(cut.count == 1)
            #expect(clean.findCycle() == nil)
            #expect(clean.topologicalSort().isValid)
        }

        private struct Example: CustomStringConvertible {
            var vertices: Int
            var edges: [(Int, Int, UInt)]
            var graph: WeightedGraph<Int, UInt> { WeightedGraph(vertices: Array(0 ..< vertices), edges: edges) }
            var description: String { "\(edges)" }

            static func random(vertices: Int, edges: Int, weights: ClosedRange<UInt>) -> Self {
                Self(
                    vertices: vertices,
                    edges: (0 ..< edges).map { _ in
                        (Int.random(in: 0 ..< vertices), Int.random(in: 0 ..< vertices), UInt.random(in: weights))
                    }
                )
            }
        }

        /// The cheapest cut leaves the vertices in some order, so trying every order finds it.
        private func cheapestCut(_ example: Example) -> UInt {
            func orders(_ items: [Int]) -> [[Int]] {
                guard !items.isEmpty else { return [[]] }
                return items.indices.flatMap { index in
                    var rest = items
                    let first = rest.remove(at: index)
                    return orders(rest).map { [first] + $0 }
                }
            }
            return orders(Array(0 ..< example.vertices)).map { order in
                example.edges.reduce(0) { order.firstIndex(of: $1.0)! < order.firstIndex(of: $1.1)! ? $0 : $0 + $1.2 }
            }.min()!
        }

        @Test func smallCyclesGetTheCheapestCut() {
            for round in 0 ..< 120 {
                let example = Example.random(vertices: 2 + round % 5, edges: Int.random(in: 0 ... 14), weights: 0 ... 5)
                let graph = example.graph
                let cut = graph.edgesBreakingCycles(weight: .value)
                #expect(cut.reduce(0) { $0 + graph[$1] } == cheapestCut(example), "\(example)")

                let few = graph.edgesBreakingCycles()
                let single = Example(vertices: example.vertices, edges: example.edges.map { ($0.0, $0.1, 1) })
                #expect(few.count == cheapestCut(single), "\(example)")
            }
        }

        /// The result has no cost, so weights can add up to more than their type holds.
        @Test func weightsCanAddUpToMoreThanTheirTypeHolds() {
            let imports = WeightedGraph<String, UInt8>(edges: [("App", "Core", 200), ("App", "Core", 200), ("Core", "App", 250)])
            #expect(imports.edgesBreakingCycles(weight: .value).map(\.source) == ["Core"])
            for (vertices, edges) in [(2, 5), (6, 20), (12, 40), (13, 60), (40, 200)] {
                for _ in 0 ..< 5 {
                    let wide = Example.random(vertices: vertices, edges: edges, weights: 0 ... 255).graph
                    let narrow = wide.mapEdgeValues { UInt8($0) }
                    #expect(narrow.edgesBreakingCycles(weight: .value) == wide.edgesBreakingCycles(weight: .value))
                }
            }
        }

        /// Without the cut nothing is cyclic, and putting any one edge back creates a cycle again.
        @Test func everyCutIsNeeded() {
            for (vertices, edges) in [(5, 12), (12, 30), (13, 60), (40, 120), (150, 700)] {
                for weights in [1 ... 1, 0 ... 50] as [ClosedRange<UInt>] {
                    let example = Example.random(vertices: vertices, edges: edges, weights: weights)
                    let graph = example.graph
                    let cut = Set(graph.edgesBreakingCycles(weight: .value))
                    #expect(graph.filterEdges { !cut.contains($0) }.findCycle() == nil, "\(example)")
                    for edge in cut {
                        #expect(graph.filterEdges { $0 == edge || !cut.contains($0) }.findCycle() != nil, "\(edge) of \(example)")
                    }
                }
            }
        }

        /// Hides a few edges that point backward in a large acyclic graph. The cuts must not outnumber them.
        /// A single graph can need one more, because a large group does not always get the smallest cut.
        @Test func aFewMistakesNeedOnlyAFewCuts() {
            var cuts = 0
            for _ in 0 ..< 10 {
                let forward = (0 ..< 900).map { _ -> (Int, Int) in
                    let a = Int.random(in: 0 ..< 299)
                    return (a, Int.random(in: a + 1 ..< 300))
                }
                let mistakes = (0 ..< 5).map { _ -> (Int, Int) in
                    let a = Int.random(in: 1 ..< 300)
                    return (a, Int.random(in: 0 ..< a))
                }
                cuts += InlineGraph(edges: forward + mistakes).edgesBreakingCycles().count
            }
            #expect(cuts <= 50)
        }

        /// The searches meet on the first edge, before the rest of the row is examined.
        @Test func aMeetingStopsTheScanAndTheNextSearchForgetsIt() {
            typealias Reach = CycleCutter<Int>.Reach
            let rows = [Array(1 ... 1000)] + Array(repeating: [], count: 1000)
            var ahead = Reach(vertexCount: rows.count)
            var behind = ahead
            ahead.restart(at: 0)
            behind.restart(at: 1)
            var examined = 0
            let met = ahead.advance(along: rows, meeting: behind) { _ in
                examined += 1
                return true
            }
            #expect(met && examined == 1)
            ahead.restart(at: 0)
            behind.restart(at: 1000)
            let metAgain = ahead.advance(along: rows, meeting: behind) { _ in true }
            #expect(metAgain && ahead.vertices == Array(0 ..< 1000))
        }

        @Test func aLargeTangleBecomesAcyclic() {
            let count = 2000
            let edges = (0 ..< count).flatMap { v in [1, 37, 97, 643].map { (v, (v + $0) % count) } }
            let modules = InlineGraph(edges: edges)
            let cut = Set(modules.edgesBreakingCycles())
            #expect(!cut.isEmpty)
            #expect(modules.filterEdges { !cut.contains($0) }.findCycle() == nil)
        }

        #if compiler(>=6.2) && (os(macOS) || os(Linux))
            @Test func anUndirectedGraphIsRejected() async {
                await #expect(processExitsWith: .failure) {
                    _ = WeightedGraph<String, UInt>(edges: [("A", "B", 1), ("B", "C", 1), ("C", "A", 1)]).undirected().edgesBreakingCycles()
                }
            }
        #endif

        /// Only the way back can be cut. Sixteen vertices are too many to try every order.
        @Test func infiniteWeightsProtectEdges() {
            let kept = (0 ..< 15).flatMap { step in
                [(step, step + 1, Double.infinity), (step, min(step + 2, 15), .infinity), (step, step + 1, .infinity)]
            }
            let tasks = WeightedGraph<Int, Double>(edges: kept + [(15, 7, 3), (15, 0, 2), (9, 4, 1)])
            let cut = tasks.edgesBreakingCycles(weight: .nonnegative(.value))
            #expect(cut.map(\.destination).sorted() == [0, 4, 7])
        }

        /// Some cycles have only infinite weights, so the cut has to include one.
        @Test func infiniteWeightsStillBreakEveryCycle() {
            for vertices in [6, 12, 13, 20] {
                for _ in 0 ..< 60 {
                    let edges = (0 ..< vertices * 2).map { index in
                        (
                            index % vertices, index < vertices ? (index + 1) % vertices : Int.random(in: 0 ..< vertices),
                            Bool.random() ? Double.infinity : Double(Int.random(in: 0 ... 9))
                        )
                    }
                    let graph = WeightedGraph<Int, Double>(edges: edges)
                    let cut = Set(graph.edgesBreakingCycles(weight: .nonnegative(.value)))
                    #expect(graph.filterEdges { !cut.contains($0) }.findCycle() == nil, "\(edges)")
                }
            }
        }

        @Test func signedWeightsCanBeMarked() {
            let roads = WeightedGraph<String, Double>(edges: [("A", "B", 2.5), ("B", "A", 1.5)])
            #expect(roads.edgesBreakingCycles(weight: .nonnegative(.value)).map(\.source) == ["B"])
        }
    }
#endif
