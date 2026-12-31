#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct WeakComponentInputTests {
        private final class Input: IncidenceGraph, VertexListGraph {
            let links: [(Int, Int)]
            var listings = 0
            var opened: [Int] = []
            var vertexCount: Int { 4 }

            init(_ links: [(Int, Int)]) { self.links = links }

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = opened.contains(v)
                opened.append(v)
                return AnyIterator(links.indices.filter { !repeated && links[$0].0 == v }.makeIterator())
            }

            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? { links[edge].1 }
            func outDegree(of v: Int) -> Int { links.filter { $0.0 == v }.count }
        }

        @Test func firstRequestPreservesForwardAndReverseIncidences() {
            let graph = Input([(0, 1), (2, 0), (0, 1), (1, 1)])
            var edges: [Int] = []
            var finished: [[Int]] = []
            let iterator = graph.connectedComponentSequence().observing { event in
                switch event {
                    case .edgeExamined(let edge): edges.append(edge)
                    case .componentFinished(let group): finished.append(group)
                    default: break
                }
            }.makeIterator()
            #expect(graph.listings == 0)
            #expect(iterator.next() == [0, 2, 1])
            #expect(finished == [[0, 2, 1]])
            #expect(edges == [0, 2, 1, 1, 3, 0, 2])
            #expect(iterator.next() == [3])
            #expect(iterator.next() == nil)
            #expect(graph.opened == [0, 1, 2, 3])
            #expect(graph.listings == 1)
        }

        @Test func dfsAgreesWithUnionFindOnSinglePassRows() {
            for mask in 0 ..< 512 {
                let links = (0 ..< 9).compactMap { mask & (1 << $0) == 0 ? nil : ($0 / 3, $0 % 3) }
                let dfs = Input(links).connectedComponents(using: .dfs()).components.map { Set($0) }
                let unionFind = Input(links).connectedComponents(using: .unionFind()).components.map { Set($0) }
                guard dfs == unionFind else {
                    Issue.record("Edges \\(links) gave DFS \\(dfs), union-find \\(unionFind)")
                    return
                }
            }
        }
    }
#endif
