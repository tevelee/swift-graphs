import Graphs
import Testing

struct SettledVisitCancellationTests {
    private struct Visit: SettledVisit {
        let currentVertex: Int
        let readDistance: (Int) -> Int
        var origin: Int { 0 }
        var settledPredecessor: Int? { currentVertex == 0 ? nil : currentVertex - 1 }
        var settledDistance: Int { readDistance(currentVertex) }
    }

    private static func visits(_ distance: @escaping (Int) -> Int) -> AlgorithmResults<Visit, Never> {
        AlgorithmResults { _ in
            AnyIterator((0 ..< 3).lazy.map { Visit(currentVertex: $0, readDistance: distance) }.makeIterator())
        }
    }

    @Test func readsEachFinalDistanceOnceAcrossQueries() {
        var reads: [Int] = []
        let index = Self.visits { vertex in
            reads.append(vertex)
            return vertex
        }.settledPaths()

        #expect(index.distance(to: 1) == 1)
        #expect(index.origin(of: 1) == 0)
        #expect(index.distance(to: 2) == 2)
        #expect(reads == [0, 1, 2])
    }

    @Test(arguments: [1, 2])
    func cancellingADistanceDiscardsTheInterruptedSearch(destination: Int) async {
        await Task {
            var reads: [Int] = []
            let index = Self.visits { vertex in
                reads.append(vertex)
                if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }.settledPaths()

            #expect(index.distance(to: 0) == 0)
            #expect(index.distance(to: destination) == nil)
            #expect(!index.hasReached(0))
            #expect(!index.hasReached(1))
            #expect(reads == [0, 1])
        }.value
    }
}

extension SettledVisitCancellationTests {
    private typealias Network = InlineGraph<Int, SimpleEdge<Int>>

    @Test(arguments: [true, false])
    func cancelledMultiSourceVisitsSkipSetupOrDiscardTheProjectedDistance(cancelBeforeStart: Bool) async {
        await Task {
            let graph = Network(edges: [(0, 1)])
            var starts = 0
            var projections = 0
            let result = try? graph.withTaskCancellation { view in
                let search = view.search(from: 0, using: .bfs())
                let visits = MultiSourceVisits<BreadthFirstSearchVisits<CancellableGraphView<Network>>, Int>(
                    searchedGraph: view,
                    start: { observation in
                        starts += 1
                        return search.makeIterator(observation: observation)
                    },
                    distance: { visit in
                        projections += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                        return visit.settledDistance
                    }
                )
                if cancelBeforeStart { withUnsafeCurrentTask { $0?.cancel() } }
                let vertices = Array(visits.map(\.currentVertex))
                #expect(vertices.isEmpty)
                return vertices
            }
            #expect(result == nil)
            #expect(starts == (cancelBeforeStart ? 0 : 1))
            #expect(projections == (cancelBeforeStart ? 0 : 1))
        }.value
    }

    @Test func ordinaryMultiSourceVisitsStillProjectAfterTaskCancellation() async {
        await Task {
            let graph = Network(edges: [(0, 1)])
            let search = graph.search(from: 0, using: .bfs())
            let visits = MultiSourceVisits<BreadthFirstSearchVisits<Network>, Int>(
                searchedGraph: graph,
                start: { search.makeIterator(observation: $0) },
                distance: { $0.settledDistance * 2 }
            )
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(visits.map(\.settledDistance) == [0, 2])
        }.value
    }
}

extension SettledVisitCancellationTests {
    private struct ComputedVisit: SettledVisit {
        let read: (String) -> Void
        var currentVertex: Int {
            read("vertex")
            return 0
        }
        var origin: Int {
            read("origin")
            return 0
        }
        var originPredecessors: ((Int) -> Int?)? {
            read("tree")
            return nil
        }
        var settledPredecessor: Int? {
            read("edge")
            return nil
        }
        var settledDistance: Int {
            read("distance")
            return 0
        }
    }

    @Test(arguments: ["vertex", "origin", "tree", "edge", "distance"])
    func cancellationStopsReadingTheVisit(at field: String) async {
        await Task {
            var reads: [String] = []
            let visit = ComputedVisit { key in
                reads.append(key)
                if key == field { withUnsafeCurrentTask { $0?.cancel() } }
            }
            let paths = AlgorithmResults<ComputedVisit, Never> { _ in
                AnyIterator([visit].makeIterator())
            }.settledPaths()
            #expect(paths.distance(to: 0) == nil)
            #expect(!paths.hasReached(0))
            #expect(reads.last == field)
        }.value
    }
}

extension SettledVisitCancellationTests {
    enum Publication: CaseIterable, Sendable {
        case tree, label, match
    }

    private final class Key: Hashable {
        var onHash: (() -> Void)?
        var onMatch: (() -> Void)?

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }

        static func == (lhs: Key, rhs: Key) -> Bool {
            guard lhs === rhs else { return false }
            lhs.onMatch?()
            return true
        }
    }

    private struct KeyedVisit: SettledVisit {
        let origin: Key
        let currentVertex: Key
        let read: () -> Int
        var settledDistance: Int { read() }
        var settledPredecessor: Int? { currentVertex === origin ? nil : 0 }
        var originPredecessors: ((Key) -> Int?)? { { $0 === origin ? nil : 0 } }
    }

    @Test(arguments: Publication.allCases)
    func interruptedPublicationDiscardsThePrefix(at step: Publication) async {
        await Task {
            let root = Key()
            let end = Key()
            var matched = false
            var hashedEnd = false
            let visits = [
                KeyedVisit(origin: root, currentVertex: root) { 0 },
                KeyedVisit(origin: root, currentVertex: end) {
                    // Arm only after all fields have been read, before either dictionary write.
                    root.onHash = {
                        if step == .tree { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    end.onHash = {
                        hashedEnd = true
                        if step == .label { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    end.onMatch = {
                        matched = true
                        if step == .match { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    return 1
                },
            ]
            let index = AlgorithmResults<KeyedVisit, Never> { _ in
                AnyIterator(visits.makeIterator())
            }.settledPaths()

            #expect(index.distance(to: root) == 0)
            let result = index.distance(to: end)
            root.onHash = nil
            end.onHash = nil
            end.onMatch = nil
            #expect(Task.isCancelled)
            #expect(result == nil)
            #expect(hashedEnd == (step != .tree))
            #expect(matched == (step == .match))
            #expect(!index.hasReached(root))
            #expect(!index.hasReached(end))
        }.value
    }

    enum Projection: CaseIterable {
        case distance, origin, predecessor
    }

    @Test(arguments: Projection.allCases, [false, true])
    func cachedLabelRead(projection: Projection, cancellable: Bool) async throws {
        try await Task {
            let first = Key()
            let winner = Key()
            let end = Key()
            let input = InlineGraph<Key, SimpleEdge<Key>>(edges: [(winner, end)])
            func check<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Key, G.EdgeDescriptor == SimpleEdge<Key> {
                var examined: [Key] = []
                let paths = graph.search(
                    fromAnyOf: [first, winner],
                    using: .bfs().observing(.vertexExamined) { examined.append($0) }
                ).settledPaths()
                #expect(paths.distance(to: end) == 1)
                let prefix = examined
                var hashes = 0
                end.onHash = {
                    hashes += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                switch projection {
                    case .distance:
                        #expect(paths.distance(to: end) == (cancellable ? nil : 1))
                    case .origin:
                        #expect(paths.origin(of: end) === (cancellable ? nil : winner))
                    case .predecessor:
                        #expect(paths.predecessorEdge(of: end)?.source === (cancellable ? nil : winner))
                }
                end.onHash = nil
                #expect(Task.isCancelled)
                #expect(hashes == 1)
                #expect(paths.hasReached(end))
                #expect(examined == prefix)
            }
            if cancellable {
                check(try input.withTaskCancellation { $0 })
            } else {
                check(input)
            }
        }.value
    }
}
