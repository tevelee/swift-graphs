import Graphs
import Testing

struct BreadthFirstCollectionTests {
    private final class Input: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let rows = [[0, 1, 2, 3, 4], [5], [6, 7], [8]]
        let targets: [Int?] = [0, nil, 2, 1, 2, 3, 1, 3, 0]
        var opened: [Int] = []
        var resolved: [Int] = []

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = opened.contains(vertex)
            opened.append(vertex)
            return AnyIterator((repeated ? [] : rows[vertex]).makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { rows[vertex].count }
        func source(of edge: Int) -> Int? { rows.firstIndex { $0.contains(edge) } }
        func destination(of edge: Int) -> Int? {
            resolved.append(edge)
            return targets[edge]
        }
    }

    @Test(arguments: [false, true])
    func collectsEveryExaminedEdgeInOrder(reject: Bool) {
        let input = Input()
        var candidates: [Int] = []
        let search = BreadthFirstSearch<Input>()
        let strategy =
            reject
            ? search.allowingTraversal { from, to in
                candidates.append(to)
                return from != 0 || to != 1
            } : search
        let actual = input.traverse(from: 0, using: strategy)
        #expect(actual.vertices == [0, 2, 1, 3])
        #expect(actual.edges == [0, 1, 2, 3, 4, 6, 7, 5, 8])
        #expect(input.opened == actual.vertices)
        #expect(input.resolved == actual.edges)
        #expect(candidates == (reject ? [2, 1, 1, 3] : []))
    }

    @Test func observedAndLimitedTraversalsKeepTheirOwnStoppingPoints() {
        var examined: [Int] = []
        let limited = BreadthFirstSearch<Input>().stoppingAfterExpanding(1)
        let result = Input().traverse(from: 0, using: limited)
        let observed = Input().traverse(from: 0, using: limited.observing(.edgeExamined) { examined.append($0) })
        #expect(result.vertices == [0])
        #expect(result.edges == [0, 1, 2, 3, 4])
        #expect(observed.vertices == result.vertices)
        #expect(observed.edges == result.edges)
        #expect(examined == result.edges)
        let none = Input().traverse(from: 0, using: .bfs().stoppingAfterDiscovering(0))
        #expect(none.vertices.isEmpty)
        #expect(none.edges.isEmpty)
    }

    @Test func interruptedPolicyLeavesOnlyTheExaminedPrefix() async {
        await Task {
            let input = Input()
            let result = try? input.withTaskCancellation { graph in
                let prefix = graph.traverse(
                    from: 0,
                    using: .bfs().allowingTraversal { _, _ in
                        withUnsafeCurrentTask { $0?.cancel() }
                        return true
                    }
                )
                #expect(prefix.vertices == [0])
                #expect(prefix.edges == [0, 1, 2])
                return prefix
            }
            #expect(result == nil)
            #expect(input.opened == [0])
            #expect(input.resolved == [0, 1, 2])
        }.value
    }

    @Test func collectingExaminedEdgesNeedsNoMoreHashingThanTheDistanceScan() {
        final class Job: Hashable {
            var hashes = 0

            static func == (lhs: Job, rhs: Job) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }

        let jobs = (0 ..< 128).map { _ in Job() }
        let graph = InlineGraph(vertices: jobs) { job in job === jobs[0] ? Array(jobs.dropFirst()) : [] }
        for job in jobs { job.hashes = 0 }
        let depths = graph.unweightedDistances(from: jobs[0])
        let scan = jobs.reduce(0) { $0 + $1.hashes }
        for job in jobs { job.hashes = 0 }
        let visits = graph.traverse(from: jobs[0], using: .bfs())
        let hashes = jobs.reduce(0) { $0 + $1.hashes }
        #expect(depths.count == jobs.count)
        #expect(visits.vertices == jobs)
        #expect(hashes <= scan)
    }
}
