import Graphs
import Testing

struct IterativeReplayTests {
    private final class Input: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let edges = [(0, 1), (0, 2), (1, 2), (2, 3)]
        var opened: [Int] = []
        var pulled: [Int] = []

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            defer { opened.append(vertex) }
            guard !opened.contains(vertex) else { return AnyIterator { nil } }
            var row = edges.indices.filter { edges[$0].0 == vertex }.makeIterator()
            return AnyIterator {
                guard let edge = row.next() else { return nil }
                self.pulled.append(edge)
                return edge
            }
        }

        func outDegree(of vertex: Int) -> Int { edges.filter { $0.0 == vertex }.count }
        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? { edges[edge].1 }
    }

    @Test func shorterRouteReusesTheRowAtTheCutoff() {
        let input = Input()
        var visits = input.search(from: 0, using: .dfs().withinDepth(2, revisiting: .whenShallower)).makeIterator()
        #expect(input.opened.isEmpty)
        #expect(visits.next()?.currentVertex == 2)
        #expect(input.pulled == [0, 2, 3])
        #expect(visits.next()?.currentVertex == 1)
        #expect(visits.next()?.vertices(to: 3, in: input) == [0, 2, 3])
        #expect(input.opened == [0, 1, 2, 3])
        #expect(input.pulled == [0, 2, 3, 1])
    }

    @Test func passesRepeatExaminationsAndPoliciesWithoutRepeatingInput() {
        let input = Input()
        var examined: [Int] = []
        var allowed: [Int] = []
        let result = input.traverse(
            from: 0,
            using: .iterativelyDeepeningDFS(maxDepth: 2).allowingTraversal { step in
                allowed.append(step.via)
                return true
            }.observing(.edgeExamined) { examined.append($0) }
        )
        #expect(result.vertices == [0, 1, 2, 3])
        #expect(examined == [0, 1, 0, 1, 2, 3, 0, 1, 2, 3, 3])
        #expect(allowed == [0, 1, 0, 2, 1, 3])
        #expect(input.opened == [0, 1, 2, 3])
        #expect(input.pulled == [0, 1, 2, 3])
    }

    @Test func copiedIteratorsAndEarlierResultsKeepTheirOwnPassState() throws {
        let input = Input()
        var iterator = input.search(from: 0, using: .iterativelyDeepeningDFS()).makeIterator()
        let rootResult = iterator.next()
        let root = try #require(rootResult)
        let firstResult = iterator.next()
        let first = try #require(firstResult)
        var copy = iterator

        let sharedResult = iterator.next()
        let shared = try #require(sharedResult)
        let leafResult = iterator.next()
        let leaf = try #require(leafResult)
        #expect(iterator.next() == nil)
        #expect(copy.next()?.currentVertex == 2)
        #expect(copy.next()?.vertices(to: 3, in: input) == [0, 2, 3])
        #expect(copy.next() == nil)

        // The root's clock restarts on every pass. A retained result only knows
        // about discoveries and finishes up to the point when it was yielded.
        #expect(root.finishTime(of: 0) == .finished(2))
        #expect(root.depth(of: 1) == nil)
        #expect(first.discoveryTime(of: 0) == .discovered(1))
        #expect(first.finishTime(of: 1) == .finished(3))
        #expect(first.depth(of: 2) == nil)
        #expect(shared.depth(of: 2) == 1)
        #expect(shared.depth(of: 3) == nil)
        #expect(leaf.discoveryTime(of: 0) == .discovered(1))
        #expect(leaf.vertices(to: 3, in: input) == [0, 2, 3])
        #expect(input.opened == [0, 1, 2, 3])
        #expect(input.pulled == [0, 1, 2, 3])
    }

    @Test func cancellingDuringReplayStopsBeforeTheNextExamination() async {
        await Task {
            let input = Input()
            var examined: [Int] = []
            let completed: Void? = try? input.withTaskCancellation { graph in
                let visits = graph.search(
                    from: 0,
                    using: .iterativelyDeepeningDFS().observing(.edgeExamined) { edge in
                        if examined.contains(edge) { withUnsafeCurrentTask { $0?.cancel() } }
                        examined.append(edge)
                    }
                )
                #expect(visits.map(\.currentVertex) == [0])
            }
            #expect(completed == nil)
            #expect(examined == [0, 1, 0])
            #expect(input.opened == [0])
            #expect(input.pulled == [0, 1])
        }.value
    }
}
