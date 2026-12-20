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
