import Graphs
import Testing

struct SavedPathTests {
    @Test(arguments: [true, false])
    func interruptedSourceComparison(stoppingAtRoot: Bool) async throws {
        final class Key: Hashable {
            var stop = false
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
            static func == (lhs: Key, rhs: Key) -> Bool {
                if lhs.stop { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs === rhs
            }
        }
        final class Visit: ShortestPathResult {
            let source = Key()
            var reads = 0
            func distance(to vertex: Key) -> Cost<Int> { .finite(1) }
            func predecessorEdge(of vertex: Key) -> SimpleEdge<Key>? {
                reads += 1
                return SimpleEdge(source: source, destination: vertex)
            }
        }

        try await Task {
            let visit = Visit()
            let end = Key()
            let input = InlineGraph<Key, SimpleEdge<Key>>(edges: [(visit.source, end)])
            let checked = try input.withTaskCancellation { $0 }
            if stoppingAtRoot { visit.source.stop = true } else { end.stop = true }
            #expect(visit.shortestPath(to: end, in: checked) == nil)
            #expect(Task.isCancelled)
            #expect(visit.reads == (stoppingAtRoot ? 1 : 0))
            #expect(visit.shortestPath(to: end, in: input)?.edges.count == 1)
        }.value
    }

    typealias Line = InlineGraph<String, SimpleEdge<String>>

    private struct LegacyStrategy: SingleSourceShortestPathAlgorithm {
        typealias Graph = Line
        typealias Event = Never
        typealias Weight = Int

        func shortestPaths(
            from source: String,
            in graph: Line,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<String, SimpleEdge<String>, Int> {
            .init(distances: [source: .finite(0)], predecessors: [:], hasNegativeCycle: false)
        }
    }

    @Test func graphBindsAnOriginForAThirdPartyStrategyUsingTheOldInitializer() {
        let line = Line(edges: [("A", "B")])
        let saved = line.shortestPaths(from: "A", using: LegacyStrategy())
        #expect(saved.path(to: "A", in: line)?.vertices == ["A"])
        let manual = SingleSourceShortestPaths<String, SimpleEdge<String>, Int>(distances: ["A": .finite(0)], predecessors: [:], hasNegativeCycle: false)
        #expect(saved.source == "A" && manual.source == nil)
        #expect(manual.path(to: "A", in: line) == nil)
        #expect(manual.path(from: "A", to: "A", in: line)?.edges.isEmpty == true)
    }

    @Test func invalidPredecessorsCannotProduceARoute() {
        let line = Line(edges: [("A", "B"), ("B", "B")])
        let edges = line.edges()
        let cyclic = SingleSourceShortestPaths<String, SimpleEdge<String>, Int>(
            source: "A",
            distances: ["B": .finite(1)],
            predecessors: ["B": edges[1]],
            hasNegativeCycle: false
        )
        #expect(cyclic.path(to: "B", in: line) == nil)
        let stale = SingleSourceShortestPaths<String, SimpleEdge<String>, Int>(
            source: "A",
            distances: ["C": .finite(1)],
            predecessors: ["C": edges[0]],
            hasNegativeCycle: false
        )
        #expect(stale.path(to: "C", in: line) == nil)
    }

    @Test func allPairsAndVisitRejectStaleOrCyclicPredecessors() {
        struct Visit: ShortestPathResult {
            let source = "A"
            let edge: SimpleEdge<String>
            func distance(to vertex: String) -> Cost<Int> { .finite(1) }
            func predecessorEdge(of vertex: String) -> SimpleEdge<String>? { edge }
        }
        let line = Line(edges: [("A", "B"), ("B", "B")])
        for (destination, edge) in zip(["C", "B"], line.edges()) {
            let all = AllPairsShortestPaths<String, SimpleEdge<String>, Int>(
                distances: ["A": [destination: .finite(1)]],
                predecessors: ["A": [destination: edge]]
            )
            #expect(all.path(from: "A", to: destination, in: line) == nil)
            #expect(Visit(edge: edge).shortestPath(to: destination, in: line) == nil)
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func visitsDistinguishZeroLengthPathsFromUnreachableDestinations() throws {
            let line = Line(edges: [("A", "B"), ("C", "C")])
            let visit = try #require(line.search(from: "A", using: .dijkstra(weight: .uniform(UInt(1)))).first { $0.currentVertex == "B" })
            #expect(visit.shortestPath(to: "A", in: line)?.vertices == ["A"])
            #expect(visit.shortestPath(to: "B", in: line)?.vertices == ["A", "B"])
            #expect(visit.shortestPath(to: "C", in: line) == nil)
        }

        @Test func savedRoutesUseTheirOriginalSourceAcrossSeveralQueries() {
            let line = Line(edges: [("A", "B"), ("B", "C")])
            let bellman = BellmanFordShortestPath<Line, Int>(weight: .uniform(0))
            let spfa = SPFAShortestPath<Line, Int>(weight: .uniform(0))
            for saved in [bellman.shortestPaths(from: "A", in: line), line.shortestPaths(from: "A", using: spfa), spfa.shortestPaths(from: "A", in: line)] {
                #expect(saved.path(to: "C", in: line)?.vertices == ["A", "B", "C"])
                #expect(saved.path(to: "B", in: line)?.edges.count == 1)
                #expect(saved.path(to: "A", in: line)?.vertices == ["A"])
                #expect(saved.path(to: "D", in: line) == nil)
                #expect(saved.path(from: "B", to: "C", in: line) == nil)
                #expect(saved.path(from: "B", to: "B", in: line) == nil)
            }
            let cycle = Line(edges: [("A", "B"), ("B", "A")])
            let invalid = cycle.shortestPaths(from: "A", using: .bellmanFord(weight: .uniform(-1)))
            #expect(invalid.hasNegativeCycle)
            #expect(invalid.path(to: "A", in: cycle) == nil)
        }
    #endif
}
