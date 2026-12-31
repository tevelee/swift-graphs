import Graphs
import Testing

struct SavedPathTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func reopeningChangesThePredecessorChainBeforeTheNextRelaxation() throws {
            let graph = WeightedGraph<String, UInt>(edges: [("S", "A", 4), ("S", "B", 1), ("B", "A", 1), ("A", "T", 5)])
            let visits = graph.search(
                from: "S",
                using: .aStar(weight: .value, heuristic: .init { vertex, _ in vertex == "B" ? UInt(5) : UInt(0) })
            )
            let steps = Array(visits)
            let before = try #require(steps.first { $0.currentVertex == "A" })
            let reopened = try #require(steps.first { $0.currentVertex == "B" })
            let after = try #require(steps.last { $0.currentVertex == "A" })
            #expect(before.recordedPath(to: "T", in: graph)?.vertices == ["S", "A", "T"])
            let route = try #require(reopened.recordedPath(to: "T", in: graph))
            #expect(route.vertices == ["S", "B", "A", "T"])
            #expect(reopened.distance(to: "T") == .finite(9))
            #expect(route.edges.reduce(UInt(0)) { $0 + graph[$1] } == 7)
            #expect(after.distance(to: "T") == .finite(7))
            #expect(after.recordedPath(to: "T", in: graph)?.vertices == route.vertices)
        }

        @Test func aRecordedRouteIsOnlyASnapshot() throws {
            let trains = WeightedGraph<Int, UInt>(edges: [(0, 2, 45), (0, 1, 10), (1, 2, 15)])
            var examined: [Int] = []
            let search = trains.search(from: 0, using: .dijkstra(weight: .value).observing(.vertexExamined) { examined.append($0) })
            var iterator = search.makeIterator()
            let firstVisit = iterator.next()
            let first = try #require(firstVisit)
            #expect(first.hasPath(to: 2))
            #expect(first.distance(to: 2) == .finite(45))
            #expect(first.recordedPath(to: 2, in: trains)?.vertices == [0, 2])
            #expect(examined == [0])
            _ = iterator.next()
            let lastVisit = iterator.next()
            let last = try #require(lastVisit)
            #expect(last.currentDistance() == 25)
            #expect(last.recordedPath(to: 2, in: trains)?.vertices == [0, 1, 2])
            #expect(first.recordedPath(to: 2, in: trains)?.vertices == [0, 2])
            #expect(examined == [0, 1, 2])
        }
    #endif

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
            #expect(visit.recordedPath(to: end, in: checked) == nil)
            #expect(Task.isCancelled)
            #expect(visit.reads == (stoppingAtRoot ? 1 : 0))
            #expect(visit.recordedPath(to: end, in: input)?.edges.count == 1)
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
        #expect(saved.path(to: "A")?.vertices == ["A"])
        let manual = SingleSourceShortestPaths<String, SimpleEdge<String>, Int>(distances: ["A": .finite(0)], predecessors: [:], hasNegativeCycle: false)
        #expect(saved.source == "A" && manual.source == nil)
        #expect(saved.unbound.source == "A")
        #expect(BoundPaths(graph: line, paths: manual).source == nil)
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
            #expect(Visit(edge: edge).recordedPath(to: destination, in: line) == nil)
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func visitsDistinguishZeroLengthPathsFromUnreachableDestinations() throws {
            let line = Line(edges: [("A", "B"), ("C", "C")])
            let visit = try #require(line.search(from: "A", using: .dijkstra(weight: .uniform(UInt(1)))).first { $0.currentVertex == "B" })
            #expect(visit.recordedPath(to: "A", in: line)?.vertices == ["A"])
            #expect(visit.recordedPath(to: "B", in: line)?.vertices == ["A", "B"])
            #expect(visit.recordedPath(to: "C", in: line) == nil)
        }

        @Test func savedRoutesUseTheirOriginalSourceAcrossSeveralQueries() {
            let line = Line(edges: [("A", "B"), ("B", "C")])
            let bellman = BellmanFord<Line, Int>(weight: .uniform(0))
            let spfa = SPFA<Line, Int>(weight: .uniform(0))
            for saved in [
                bellman.shortestPaths(from: "A", in: line), line.shortestPaths(from: "A", using: spfa).unbound, spfa.shortestPaths(from: "A", in: line),
            ] {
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
            #expect(invalid.path(to: "A") == nil)
        }
    #endif
}
