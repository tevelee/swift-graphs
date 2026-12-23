import Foundation
import Graphs
import Testing

/// A graph whose shape only depends on the seed, with loops, parallel edges, isolated vertices and several components.
private struct Sample: CustomTestStringConvertible {
    let vertexCount: Int
    let edgeCount: Int
    let seed: UInt64

    var testDescription: String { "\(vertexCount) vertices, \(edgeCount) edges" }

    static let all = [
        Sample(vertexCount: 0, edgeCount: 0, seed: 1),
        Sample(vertexCount: 1, edgeCount: 1, seed: 2),
        Sample(vertexCount: 2, edgeCount: 2, seed: 3),
        Sample(vertexCount: 3, edgeCount: 4, seed: 4),
        Sample(vertexCount: 40, edgeCount: 60, seed: 5),
        Sample(vertexCount: 127, edgeCount: 500, seed: 6),
        Sample(vertexCount: 128, edgeCount: 700, seed: 7),
        Sample(vertexCount: 129, edgeCount: 900, seed: 8),
        Sample(vertexCount: 300, edgeCount: 1800, seed: 9),
    ]

    /// Costs can be negative, but every cycle costs zero or more.
    func edges() -> [(Int, Int, Int)] {
        var state = seed
        func random(below limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(limit))
        }
        let heights = (0 ..< vertexCount).map { _ in random(below: 50) }
        return (0 ..< edgeCount).map { _ in
            let source = random(below: vertexCount)
            let destination = random(below: vertexCount)
            let cost = random(below: 20) + heights[source] - heights[destination]
            return (source, destination, cost)
        }
    }

    func unweighted() -> InlineGraph<Int, SimpleEdge<Int>> {
        InlineGraph(vertices: 0 ..< vertexCount, edges: edges().map { ($0.0, $0.1) })
    }
}

/// Records events, and pauses now and then so that another core would get time to join and mix up their order.
private final class EventLog {
    private(set) var events: [String] = []

    func add(_ event: some Any) {
        events.append("\(event)")
        if events.count % 100 == 0 { usleep(200) }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    struct MulticoreCentralityTests {
        @Test(arguments: Sample.all)
        fileprivate func betweennessIsTheSameOnAnyNumberOfCores(_ sample: Sample) {
            let graph = sample.unweighted()
            let expected = graph.centrality(using: .betweenness())
            for limit in [nil, 1, 2, 5] {
                let result = graph.centrality(using: .betweenness().multicore(limit: limit))
                #expect(result.values == expected.values)
                #expect(result.verticesByCentrality() == expected.verticesByCentrality())
            }
        }

        @Test(arguments: Sample.all)
        fileprivate func rawUndirectedBetweennessIsTheSame(_ sample: Sample) {
            let graph = sample.unweighted()
            let algorithm = BetweennessCentrality<InlineGraph<Int, SimpleEdge<Int>>>(normalized: false, isDirected: false)
            let expected = graph.centrality(using: algorithm)
            let result = graph.centrality(using: algorithm.multicore())
            #expect(result.values == expected.values)
        }

        @Test(arguments: Sample.all)
        fileprivate func closenessIsTheSameOnAnyNumberOfCores(_ sample: Sample) {
            // A ring through all vertices gives every source a score above zero.
            let ring = (0 ..< sample.vertexCount).map { ($0, ($0 + 1) % sample.vertexCount) }
            let connected = InlineGraph(vertices: 0 ..< sample.vertexCount, edges: sample.edges().map { ($0.0, $0.1) } + ring)
            for graph in [sample.unweighted(), connected] {
                let expected = graph.centrality(using: .closeness())
                for limit in [nil, 1, 2, 5] {
                    let result = graph.centrality(using: .closeness().multicore(limit: limit))
                    #expect(result.values == expected.values)
                    #expect(result.verticesByCentrality() == expected.verticesByCentrality())
                }
            }
        }

        /// Belongs to one thread. The other cores never see it.
        private final class Stop: Hashable {
            var visits = 0

            static func == (a: Stop, b: Stop) -> Bool { a === b }
            func hash(into hasher: inout Hasher) {
                visits += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test func verticesDoNotHaveToBeSendable() {
            let stops = (0 ..< 200).map { _ in Stop() }
            let line = InlineGraph(edges: zip(stops, stops.dropFirst()).map { ($0, $1) })
            let through = line.centrality(using: .betweenness().unnormalized().multicore())
            // Stop 100 lies between the 100 stops before it and the 99 stops after it.
            #expect(through.centrality(for: stops[100]) == 9900)
            #expect(line.centrality(using: .closeness().multicore()).centrality(for: stops[0]) == 0.01)
        }

        @Test func observedRunsReportTheSameEventsInOrder() {
            func events<A: CentralityAlgorithm>(_ algorithm: A) -> [String] where A.Graph == InlineGraph<Int, SimpleEdge<Int>> {
                let log = EventLog()
                _ = Sample.all[5].unweighted().centrality(using: algorithm.observing { log.add($0) })
                return log.events
            }
            let between = events(BetweennessCentrality().multicore())
            #expect(!between.isEmpty)
            #expect(between == events(BetweennessCentrality()))
            let close = events(ClosenessCentrality().multicore())
            #expect(!close.isEmpty)
            #expect(close == events(ClosenessCentrality()))
        }

        @Test func cancelledTasksHaveNoScores() async throws {
            let task = Task {
                let graph = Sample.all[8].unweighted()
                let view = try graph.withTaskCancellation { $0 }
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(view.centrality(using: .betweenness().multicore()).values.isEmpty)
                #expect(view.centrality(using: .closeness().multicore()).values.isEmpty)
                // Only a graph that opted in stops early.
                #expect(graph.centrality(using: .betweenness().multicore()).values.count == 300)
                #expect(graph.centrality(using: .closeness().multicore()).values.count == 300)
            }
            try await task.value
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct MulticoreJohnsonTests {
        @Test(arguments: Sample.all)
        fileprivate func tablesAreTheSameOnAnyNumberOfCores(_ sample: Sample) {
            let graph = WeightedGraph<Int, Int>(vertices: Array(0 ..< sample.vertexCount), edges: sample.edges())
            let expected = graph.shortestPathsForAllPairs(using: .johnson(weight: .value))
            #expect(expected.distances.count == sample.vertexCount)
            for limit in [nil, 1, 2, 5] {
                let table = graph.shortestPathsForAllPairs(using: .johnson(weight: .value).multicore(limit: limit))
                #expect(table.distances == expected.distances)
                let samePredecessors = table.predecessors == expected.predecessors
                #expect(samePredecessors)
            }
        }

        @Test func negativeCyclesLeaveNoTable() {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (1, 0, -2)
            }
            let table = graph.shortestPathsForAllPairs(using: .johnson(weight: .value).multicore())
            #expect(table.distances.isEmpty && table.predecessors.isEmpty)
        }

        @Test func roundedPrioritiesAreRepairedOnEveryCore() {
            // The same route as in JohnsonPrecisionTests: vertex 1 settles before the better route via 2.
            let graph = WeightedGraph<Int, Double> {
                (0, 1, 2)
                (0, 2, 3)
                (2, 1, -2)
                (1, 3, 1)
                (4, 2, -Double(1 << 54))
            }
            let table = graph.shortestPathsForAllPairs(using: .johnson(weight: .value).multicore())
            #expect(table.distance(from: 0, to: 1) == .finite(1))
            #expect(table.distance(from: 0, to: 3) == .finite(2))
        }

        @Test func observedRunsReportTheSameEventsInOrder() {
            // Large enough to use several cores without the observation.
            let graph = WeightedGraph<Int, Int>(vertices: Array(0 ..< 300), edges: Sample.all[8].edges())
            func events(_ algorithm: Johnson<WeightedGraph<Int, Int>, Int>) -> [String] {
                let log = EventLog()
                _ = graph.shortestPathsForAllPairs(using: algorithm.observing { log.add($0) })
                return log.events
            }
            let observed = events(Johnson(weight: .value).multicore())
            #expect(!observed.isEmpty)
            #expect(observed == events(Johnson(weight: .value)))
        }

        /// Counts the additions that run at the same time, and can cancel a task after some of them.
        private final class Meter: @unchecked Sendable {
            private let lock = NSLock()
            private var running = 0
            private var task: UnsafeCurrentTask?
            private var remaining = Int.max
            private(set) var mostAtOnce = 0
            private(set) var total = 0
            private(set) var totalAfterCancelling = 0
            /// Sleeps in every hundredth addition, so that another core gets time to join.
            let pauses: Bool

            init(pauses: Bool = false) { self.pauses = pauses }

            func cancel(_ task: UnsafeCurrentTask?, after count: Int) {
                self.task = task
                remaining = count
            }

            func measure<Value>(_ add: () -> Value) -> Value {
                lock.lock()
                running += 1
                total += 1
                mostAtOnce = max(mostAtOnce, running)
                if remaining == 0 { totalAfterCancelling += 1 } else { remaining -= 1 }
                if remaining == 0 { task?.cancel() }
                let sleeps = pauses && total % 100 == 0
                lock.unlock()
                if sleeps { usleep(200) }
                let sum = add()
                lock.lock()
                running -= 1
                lock.unlock()
                return sum
            }
        }

        private struct Toll: AdditiveArithmetic, Comparable, Sendable {
            var cents: Int
            var meter: Meter?

            static var zero: Self { Toll(cents: 0) }
            static func == (a: Self, b: Self) -> Bool { a.cents == b.cents }
            static func < (a: Self, b: Self) -> Bool { a.cents < b.cents }
            static func - (a: Self, b: Self) -> Self { Toll(cents: a.cents - b.cents, meter: a.meter ?? b.meter) }
            static func + (a: Self, b: Self) -> Self {
                guard let meter = a.meter ?? b.meter else { return Toll(cents: a.cents + b.cents) }
                return meter.measure { Toll(cents: a.cents + b.cents, meter: meter) }
            }
        }

        private func ring(_ count: Int, meter: Meter) -> WeightedGraph<Int, Toll> {
            WeightedGraph(vertices: Array(0 ..< count), edges: (0 ..< count).map { ($0, ($0 + 1) % count, Toll(cents: 1, meter: meter)) })
        }

        /// The most additions that ran at the same time.
        private func overlap(limit: Int?) -> Int {
            let meter = Meter(pauses: true)
            let table = ring(200, meter: meter).shortestPathsForAllPairs(using: .johnson(weight: .value).multicore(limit: limit))
            #expect(table.distance(from: 3, to: 2) == .finite(Toll(cents: 199)))
            return meter.mostAtOnce
        }

        @Test func searchesOverlapUpToTheLimit() {
            #expect(overlap(limit: 1) == 1)
            guard ProcessInfo.processInfo.activeProcessorCount > 1 else { return }
            // While other tests use every core, the calling thread does all the work alone. Try again until one is free.
            let withTwo = (0 ..< 50).lazy.map { _ in overlap(limit: 2) }.first { $0 > 1 }
            #expect(withTwo == 2)
            let withAll = (0 ..< 50).lazy.map { _ in overlap(limit: nil) }.first { $0 > 1 }
            #expect(withAll != nil)
        }

        @Test func cancellingStopsTheOtherCores() async throws {
            guard ProcessInfo.processInfo.activeProcessorCount > 1 else { return }
            // A busy machine may leave no other core to stop. Try again until one takes part.
            for _ in 0 ..< 50 {
                let task = Task {
                    let meter = Meter(pauses: true)
                    let graph = ring(400, meter: meter)
                    // Every source takes 400 additions or more. The first ones prepare the search.
                    withUnsafeCurrentTask { meter.cancel($0, after: 10_000) }
                    let view = try graph.withTaskCancellation { $0 }
                    let table = view.shortestPathsForAllPairs(using: .johnson(weight: .value).multicore())
                    return (table.distances.count, meter.totalAfterCancelling, meter.mostAtOnce)
                }
                let (distances, late, atOnce) = try await task.value
                #expect(distances == 0)
                // The other cores may finish the search they are in, but not start on the remaining 150,000 additions.
                #expect(late < 60_000)
                if atOnce > 1 { return }
            }
            Issue.record("No other core took part.")
        }
    }
#endif
