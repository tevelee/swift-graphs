#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct PathInputTests {
        private final class Input: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let edges = [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4)]
            var opened: [Int] = []
            var pulled: [Int] = []

            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                defer { opened.append(vertex) }
                guard !opened.contains(vertex) else { return AnyIterator { nil } }
                var iterator = edges.indices.filter { edges[$0].0 == vertex }.makeIterator()
                return AnyIterator {
                    guard let edge = iterator.next() else { return nil }
                    self.pulled.append(edge)
                    return edge
                }
            }

            func outDegree(of vertex: Int) -> Int { edges.filter { $0.0 == vertex }.count }
            func source(of edge: Int) -> Int? { edges[edge].0 }
            func destination(of edge: Int) -> Int? { edges[edge].1 }
        }

        @Test func backtrackingResumesTheParentAndReusesTheSharedSuffix() {
            let input = Input()
            var paths = input.allPaths(from: 0, to: 4).makeIterator()
            #expect(paths.next()?.edges == [0, 2, 4])
            #expect(input.pulled == [0, 2, 4])
            #expect(paths.next()?.edges == [1, 3, 4])
            #expect(paths.next() == nil)
            #expect(input.pulled == [0, 2, 4, 1, 3])
            #expect(input.opened == [0, 1, 3, 2])
        }

        @Test func aReplayedEdgeUsesTheCurrentPathForAdmission() {
            let input = Input()
            var arrivals: [Int?] = []
            let strategy = DFSAllPathsAlgorithm<Input>().allowingTraversal { step in
                guard step.to == 4 else { return true }
                arrivals.append(step.previousEdge)
                return step.previousEdge == 3
            }
            #expect(input.allPaths(from: 0, to: 4, using: strategy).map(\.edges) == [[1, 3, 4]])
            #expect(arrivals == [2, 3])
        }

        @Test(arguments: [false, true])
        func spurSearchesRetainInputAndReconsiderExclusions(bounded: Bool) {
            let input = Input()
            let cost = CostDefinition<Input, UInt>.edge { $0 == 0 ? 5 : 1 }
            let paths =
                bounded
                ? input.kShortestPaths(from: 0, to: 4, k: 3, using: .yen(weight: cost))
                : Array(input.allPaths(from: 0, to: 4, using: .yen(weight: cost)))
            #expect(paths.map(\.edges) == [[1, 3, 4], [0, 2, 4]])
            #expect(input.opened.sorted() == [0, 1, 2, 3])
            #expect(input.pulled.sorted() == [0, 1, 2, 3, 4])
        }
    }
#endif
