import Graphs
import Testing

struct BreadthFirstGoalCancellationTests {
    enum Mode: CaseIterable, Sendable {
        case discovery, observed, budgeted
    }

    @Test(arguments: Mode.allCases, [0, 1])
    func cancellingAMatchingGoalDiscardsItsDistance(_ mode: Mode, target: Int) async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let view = try graph.withTaskCancellation { $0 }
            var checked: [Int] = []
            func goal(_ vertex: Int) -> Bool {
                checked.append(vertex)
                guard vertex == target else { return false }
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            let distance: Int?
            switch mode {
                case .discovery:
                    distance = view.shortestDistance(from: 0, until: goal, using: .bfs())
                case .observed:
                    distance = view.shortestDistance(from: 0, until: goal, using: .bfs().observing { _ in })
                case .budgeted:
                    distance = view.shortestDistance(from: 0, until: goal, using: .bfs().stoppingAfterExpanding(2))
            }
            #expect(Task.isCancelled && distance == nil)
            #expect(checked == Array(0 ... target))
            #expect(graph.shortestDistance(from: 0, to: target, using: .bfs()) == target)
        }.value
    }

    @Test(arguments: [true, false], [0, 1])
    func interruptedVisitSkipsItsGoalTest(path: Bool, target: Int) async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let view = try graph.withTaskCancellation { $0 }
            var checked: [Int] = []
            let goal: (Int) -> Bool = {
                checked.append($0)
                return $0 == target
            }
            let stop: (Int) -> Void = { if $0 == target { withUnsafeCurrentTask { $0?.cancel() } } }
            if path {
                #expect(view.shortestPath(from: 0, until: goal, using: .bfs().observing(.vertexExamined, stop)) == nil)
            } else {
                #expect(view.shortestDistance(from: 0, until: goal, using: .bfs().observing(.vertexExamined, stop)) == nil)
            }
            #expect(Task.isCancelled && checked == Array(0 ..< target))
        }.value
    }

    @Test func cancelledTraversalDoesNotOfferTheNeighborAsAGoal() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            let view = try graph.withTaskCancellation { $0 }
            var checked: [Int] = []
            let distance = view.shortestDistance(
                from: 0,
                until: {
                    checked.append($0)
                    return $0 == 1
                },
                using: .bfs().allowingTraversal { _, _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }
            )
            #expect(Task.isCancelled && distance == nil)
            #expect(checked == [0])
        }.value
    }
}

extension BreadthFirstGoalCancellationTests {
    @Test func alreadyCancelledQueriesSkipTheRoot() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            let view = try graph.withTaskCancellation { $0 }
            var events = 0
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(view.unweightedDistance(from: 0, to: 0) == nil)
            #expect(view.shortestDistance(from: 0, to: 0, using: .bfs().observing { _ in events += 1 }) == nil)
            #expect(view.shortestPath(from: 0, to: 0, using: .bfs().observing { _ in events += 1 }) == nil)
            #expect(events == 0)
            #expect(graph.unweightedDistance(from: 0, to: 0) == 0)
        }.value
    }

    private struct Distances: MutablePropertyMap {
        let target: Int
        let cancelOnRead: Bool
        var values: [Int: Int] = [:]

        subscript(vertex: Int) -> Int? {
            get {
                if cancelOnRead && vertex == target { withUnsafeCurrentTask { $0?.cancel() } }
                return values[vertex]
            }
            set {
                values[vertex] = newValue
                if !cancelOnRead && vertex == target { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
    }

    @Test(arguments: [0, 1], [true, false])
    func cancellingAMapAccessStopsBeforeMatching(target: Int, onRead: Bool) async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            let view = try graph.withTaskCancellation { $0 }
            var distances = Distances(target: target, cancelOnRead: onRead)
            let result = view.unweightedDistance(from: 0, to: target, storingIn: &distances)
            #expect(Task.isCancelled && result == nil)
            #expect(distances.values[target] == (onRead ? nil : target))
        }.value
    }
}

extension BreadthFirstGoalCancellationTests {
    private final class Vertex: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }
    }

    @Test func cancelledColorLookupSkipsTraversalPolicy() async throws {
        try await Task {
            let source = Vertex()
            let target = Vertex()
            let input = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(source, target)])
            let graph = try input.withTaskCancellation { $0 }
            var traversals = 0
            let distance = graph.shortestDistance(
                from: source,
                to: target,
                using: .bfs().allowingTraversal { _, _ in
                    traversals += 1
                    return true
                }.observing(.edgeExamined) { _ in
                    target.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                }
            )
            #expect(Task.isCancelled && distance == nil)
            #expect(traversals == 0)
        }.value
    }
}

extension BreadthFirstGoalCancellationTests {
    enum Interruption: CaseIterable, Sendable {
        case examination, discovery, finish
    }

    @Test(arguments: Interruption.allCases)
    func interruptedExpansionDoesNotYieldAVisit(_ interruption: Interruption) async throws {
        try await Task {
            typealias Input = InlineGraph<Int, SimpleEdge<Int>>
            let graph = Input(edges: [(0, 1), (1, 2)])
            let view = try graph.withTaskCancellation { $0 }
            let observed = BreadthFirstSearch<CancellableGraphView<Input>>().observing { event in
                switch (interruption, event) {
                    case (.examination, .vertexExamined(1)), (.discovery, .vertexDiscovered(2)), (.finish, .vertexFinished(1)):
                        withUnsafeCurrentTask { $0?.cancel() }
                    default: break
                }
            }
            var iterator = view.search(from: 0, using: observed).makeIterator()
            let first = iterator.next()
            #expect(first?.currentVertex == 0)
            let interrupted = iterator.next()
            #expect(Task.isCancelled && interrupted == nil)
            #expect(iterator.next() == nil)
            #expect(graph.search(from: 0, using: .bfs()).map(\.currentVertex) == [0, 1, 2])
        }.value
    }

    @Test(arguments: [false, true])
    func interruptedOriginLookupSkipsExamination(separateRoots: Bool) async throws {
        try await Task {
            typealias Input = InlineGraph<Vertex, SimpleEdge<Vertex>>
            let first = Vertex()
            let second = Vertex()
            let input = Input(edges: [(first, second)])
            let view = try input.withTaskCancellation { $0 }
            var examined: [Vertex] = []
            let strategy = BreadthFirstSearch<CancellableGraphView<Input>>()
            let observe: (Vertex) -> Void = { examined.append($0) }
            let roots = [first, second]
            func check<S: Sequence>(_ visits: S) {
                var iterator = visits.makeIterator()
                _ = iterator.next()
                second.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                let interrupted = iterator.next()
                #expect(Task.isCancelled && interrupted == nil)
                #expect(examined == [first])
            }
            if separateRoots {
                check(view.search(fromAnyOf: roots, using: strategy.allowingTraversal { _ in true }.observing(.vertexExamined, observe)))
            } else {
                check(view.search(fromAnyOf: roots, using: strategy.observing(.vertexExamined, observe)))
            }
        }.value
    }
}

extension BreadthFirstGoalCancellationTests {
    @Test func boundedAndContextualQueriesSkipTheGoalsOutgoingEdges() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            expanded.append(vertex)
            return [vertex + 1]
        }

        #expect(graph.shortestDistance(from: 0, to: 1, using: .bfs().stoppingAfterExpanding(1)) == nil)
        #expect(expanded == [0])
        expanded.removeAll()
        #expect(graph.shortestDistance(from: 0, to: 1, using: .bfs().stoppingAfterExpanding(2)) == 1)
        #expect(expanded == [0])
        expanded.removeAll()
        #expect(graph.shortestDistance(from: 0, until: { $0 == 1 }, using: .bfs().withinHops(3)) == 1)
        #expect(expanded == [0])
        expanded.removeAll()
        #expect(graph.shortestDistance(from: 0, to: 1, using: .bfs().allowingTraversal { $0.to < 5 }) == 1)
        #expect(expanded == [0])
    }

    @Test func observedDistancesTestTheGoalAfterFinishingTheVisit() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var finished: [Int] = []
        var checked: [Int] = []
        let cost = graph.shortestDistance(
            from: 0,
            until: { vertex in
                checked.append(vertex)
                #expect(finished == checked)
                return vertex == 1
            },
            using: .bfs().stoppingAfterExpanding(2).observing { event in
                if case .vertexFinished(let vertex) = event { finished.append(vertex) }
            }
        )
        #expect(cost == 1)
        #expect(checked == [0, 1])
    }
}
