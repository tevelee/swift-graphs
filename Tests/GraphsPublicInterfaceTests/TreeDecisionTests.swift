import Graphs
import Testing

struct TreeDecisionTests {
    private final class Rows: UndirectedIncidenceGraph, VertexListGraph {
        struct Link {
            let from: Int
            let to: Int
        }

        let links: [[Int]]
        let exposesBothIncidences: Bool
        var listing: [Int]?
        var listings = 0
        var rows: [Int] = []
        var reads = 0

        init(_ links: [[Int]], symmetric: Bool = false) {
            self.links = links
            exposesBothIncidences = symmetric
        }

        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? (listing ?? Array(links.indices)) : []
        }

        func outgoingEdges(of v: Int) -> AnyIterator<Link> {
            var iterator = (rows.contains(v) ? [] : links[v]).makeIterator()
            rows.append(v)
            return AnyIterator {
                guard let end = iterator.next() else { return nil }
                self.reads += 1
                return Link(from: v, to: end)
            }
        }

        func source(of edge: Link) -> Int? { edge.from }
        func destination(of edge: Link) -> Int? { edge.to }
        func outDegree(of v: Int) -> Int { links[v].count }
        func edgeIdentity(of edge: Link) -> Int { min(edge.from, edge.to) * links.count + max(edge.from, edge.to) }
    }

    @Test func builtInChecksReplaySinglePassRows() {
        let strategies: [(Rows) -> Bool] = [
            { $0.isTree() },
            { $0.isTree(using: .dfs()) },
            { $0.isTree(using: .bfs()) },
            { $0.isTree(using: .singlePass()) },
        ]
        for check in strategies {
            let repeated = Rows([[], [2], [], [1, 0]])
            repeated.listing = [1, 1, 0, 3, 2, 0, 3]
            #expect(check(repeated))
            #expect(repeated.listings == 1 && repeated.rows == [1, 0, 3, 2])
            let repeatedLine = Rows([[1], [0, 2], [1]], symmetric: true)
            repeatedLine.listing = [0, 1, 0, 2]
            #expect(check(repeatedLine))
            #expect(repeatedLine.listings == 1 && repeatedLine.rows == [0, 1, 2])
            let lateRoot = Rows([[], [2], [], [1, 0]])
            #expect(check(lateRoot))
            #expect(lateRoot.listings == 1 && lateRoot.rows == [0, 1, 2, 3])
            let line = Rows([[1], [0, 2], [1]], symmetric: true)
            #expect(check(line))
            #expect(line.listings == 1 && line.rows == [0, 1, 2])
            #expect(check(Rows([])))
            #expect(check(Rows([[]])))
            #expect(!check(Rows([[1], [0], [3], []])))
            #expect(!check(Rows([[2], [2], []])))
            #expect(!check(Rows([[1, 1], [], []])))
            #expect(!check(Rows([[1, 1], [0, 0], []], symmetric: true)))
        }
    }

    @Test func onlyAnObserverNeedsTheExactCountAfterAnExtraLink() {
        let links = [[1, 2, 3, 0, 2], [3], [], []]
        let plain = Rows(links)
        #expect(!plain.isTree())
        #expect(plain.rows == [0] && plain.reads == 4)

        let observed = Rows(links)
        var counts: [Int] = []
        let strategy = CompositeTreeProperty<Rows>.bfs().observing { event in
            switch event {
                case .edgeCountChecked(let check): counts.append(check.expected)
                case .edgeCountMismatchDetected(let check): counts.append(check.actual)
                default: Issue.record("A count mismatch should stop traversal")
            }
        }
        #expect(!observed.isTree(using: strategy))
        #expect(counts == [3, 6])
        #expect(observed.rows == [0, 1, 2, 3] && observed.reads == 6)
    }

    @Test func anUndirectedLoopContributesOneLogicalEdge() {
        let graph = Rows([[0, 0, 1], [0]], symmetric: true)
        var actual: Int?
        typealias Check = SinglePassTreeProperty<Rows>
        let strategy = Check().observing(Check.EventCases.edgeCountChecked) { actual = $0.actual }
        #expect(!graph.isTree(using: strategy))
        #expect(actual == 2)
    }

    private struct DeclaredStops: TreePropertyAlgorithm {
        typealias Graph = LazyIncidenceGraph<Int, SimpleEdge<Int>, [SimpleEdge<Int>]>
        typealias Event = Int
        let stops: [Int]

        func isTree(in graph: Graph, observation: AlgorithmObservation<Int>?) -> Bool {
            observation?.receive(stops.count)
            return graph.withVertices(stops).isTree()
        }
    }

    @Test func customStrategyCanSupplyItsOwnStops() {
        let network = DeclaredStops.Graph(edges: { v in v == 0 ? [SimpleEdge(source: 0, destination: 1)] : [] })
        var counts: [Int] = []
        let strategy = DeclaredStops(stops: [0, 1]).observing { counts.append($0) }
        #expect(network.isTree(using: strategy))
        #expect(counts == [2])
    }
}
