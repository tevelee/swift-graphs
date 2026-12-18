#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct SinglePassKahnTests {
        private final class Input: IncidenceGraph, VertexListGraph {
            let links: [(Int, Int)]
            let vertexCount = 5
            var listings = 0
            var opened: [Int] = []
            var destinations: [Int] = []

            init(_ links: [(Int, Int)] = [(0, 2), (0, 2), (0, 1), (2, 3), (1, 3)]) {
                self.links = links
            }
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
            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return links[edge].1
            }
            func outDegree(of v: Int) -> Int { links.filter { $0.0 == v }.count }
        }

        @Test(arguments: [false, true])
        func scheduleKeepsParallelEdgesAndEventOrder(priority: Bool) {
            let graph = Input()
            var examined: [Int] = []
            let algorithm = priority ? Kahn<Input>().prioritizing(by: <) : Kahn<Input>()
            let result = graph.topologicalSort(using: algorithm.observing(.edgeExamined) { examined.append($0) })
            #expect(result.isValid)
            #expect(result.sortedVertices == (priority ? [0, 1, 2, 3, 4] : [0, 4, 2, 1, 3]))
            let scan = [0, 1, 2, 4, 3]
            #expect(examined == scan + (priority ? scan : [0, 1, 2, 3, 4]))
            #expect(graph.destinations == scan)
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.listings == 1)
        }

        @Test func lazyBatchesSortTiesInVertexOrder() {
            let graph = Input()
            let batches = graph.readyGenerations()
            #expect(graph.listings == 0)
            #expect(Array(batches) == [[0, 4], [1, 2], [3]])
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.listings == 1)
        }

        @Test(arguments: [false, true])
        func witnessExcludesBlockedDescendants(priority: Bool) {
            let graph = Input([(0, 1), (1, 2), (2, 1), (1, 3)])
            var cycles: [[Int]] = []
            let algorithm = priority ? Kahn<Input>().prioritizing(by: <) : Kahn<Input>()
            let result = graph.topologicalSort(using: algorithm.observing(Kahn<Input>.EventCases.cycleDetected) { cycles.append($0) })
            #expect(result.sortedVertices == [0, 4])
            #expect(result.hasCycle)
            #expect(result.cycleVertices.count == 2 && Set(result.cycleVertices) == [1, 2])
            #expect(cycles == [result.cycleVertices])
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.destinations.sorted() == Array(graph.links.indices))
        }
    }
#endif
