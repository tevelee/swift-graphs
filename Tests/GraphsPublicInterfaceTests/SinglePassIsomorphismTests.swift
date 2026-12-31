#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import Testing

    struct SinglePassIsomorphismTests {
        /// Collection counts supplied by the protocol defaults consume the same input as the search.
        private final class Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let rows: [[Int]]
            let arcs: [(Int, Int)]
            let repeatListing: Bool
            var listing: [Int]?
            var listings = 0
            var reads: [Int] = []

            init(_ targets: [[Int]], repeatListing: Bool = false) {
                self.repeatListing = repeatListing
                let pairs = targets.enumerated().flatMap { source, ends in ends.map { (source, $0) } }
                arcs = pairs
                rows = targets.indices.map { source in pairs.indices.filter { pairs[$0].0 == source } }
            }

            func vertices() -> [Int] {
                listings += 1
                return repeatListing || listings == 1 ? listing ?? Array(rows.indices) : []
            }
            func edges() -> Range<Int> { arcs.indices }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { reads.append(vertex) }
                return reads.contains(vertex) ? [] : rows[vertex]
            }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
        }

        @Test func renumberedStationsNeedOnlyOutgoingRows() {
            typealias Lines = LazyIncidenceGraph<Int, SimpleEdge<Int>, [SimpleEdge<Int>]>.WithVertices<[Int]>

            func check(_ strategy: some IsomorphismAlgorithm<Lines>) {
                var reads: [Int] = []
                func lines(_ stops: [[Int]]) -> Lines {
                    LazyIncidenceGraph(edges: { station in
                        reads.append(station)
                        return stops[station].map { SimpleEdge(source: station, destination: $0) }
                    }).withVertices([0, 1, 2, 3])
                }

                // Preserve both parallel services, the loop and the isolated station.
                let before = lines([[1, 1], [1, 2], [], []])
                let after = lines([[], [3, 3], [], [0, 3]])
                let mapping = before.findIsomorphism(to: after, using: strategy)
                #expect(mapping == [0: 1, 1: 3, 2: 0, 3: 2])
                #expect(reads.sorted() == [0, 0, 1, 1, 2, 2, 3, 3])

                let reduced = lines([[], [3], [], [0, 3]])
                #expect(!before.isIsomorphic(to: reduced, using: strategy))
            }
            check(.vf2())
            check(.weisfeilerLehman())
            check(.enhancedWeisfeilerLehman())
        }

        @Test(arguments: [false, true])
        func repeatedVerticesCannotFormABijection(repeatSource: Bool) {
            func check(_ strategy: some IsomorphismAlgorithm<Input>) {
                let left = Input([[], [], []])
                let right = Input([[], [], []])
                let repeated = repeatSource ? left : right
                repeated.listing = [0, 1, 1]
                #expect(left.findIsomorphism(to: right, using: strategy) == nil)
                #expect(left.listings == 1 && right.listings == 1)
                #expect(left.reads.isEmpty && right.reads.isEmpty)
            }
            check(.vf2())
            check(.weisfeilerLehman())
            check(.enhancedWeisfeilerLehman())
        }

        @Test(arguments: [false, true])
        func distinguishesLoopsFromACycle(repeatListing: Bool) {
            func check(_ strategy: some IsomorphismAlgorithm<Input>) {
                let loops = Input([[0], [1]], repeatListing: repeatListing)
                let cycle = Input([[1], [0]], repeatListing: repeatListing)
                #expect(!loops.isIsomorphic(to: cycle, using: strategy))
                for graph in [loops, cycle] {
                    #expect(graph.listings == 1)
                    #expect(graph.reads == [0, 1])
                }
            }
            check(.vf2())
            check(.weisfeilerLehman())
            check(.enhancedWeisfeilerLehman())
        }

        @Test
        func findsPermutedParallelArcsAndChecksEachLabel() {
            func check(_ strategy: some IsomorphismAlgorithm<Input>) {
                let first = Input([[1, 1], [2], [2]])
                let second = Input([[0], [2, 2], [0]])
                #expect(first.findIsomorphism(to: second, using: strategy) == [0: 1, 1: 2, 2: 0])
                for graph in [first, second] {
                    #expect(graph.listings == 1)
                    #expect(graph.reads == [0, 1, 2])
                }
            }
            check(.vf2())
            check(.weisfeilerLehman())
            check(.enhancedWeisfeilerLehman())
            let left = [2, 3, 5, 7]
            let right = [7, 3, 2, 5]
            check(.vf2().matchingEdges { left[$0] == right[$1] })
            check(.weisfeilerLehman().matchingEdges { left[$0] == right[$1] })
            check(.enhancedWeisfeilerLehman().matchingEdges { left[$0] == right[$1] })
            #expect(!Input([[0, 0]]).isIsomorphic(to: Input([[0, 0]]), using: .vf2().matchingEdges { _, b in b == 1 }))
        }

        @Test
        func distinguishesEqualDegreeSequencesAndDifferentVertexCounts() {
            func check(_ strategy: some IsomorphismAlgorithm<Input>) {
                let cycle = Input([[1], [2], [3], [0]])
                let pairs = Input([[1], [0], [3], [2]])
                #expect(cycle.findIsomorphism(to: pairs, using: strategy) == nil)
                #expect(!Input([[], []]).isIsomorphic(to: Input([[]]), using: strategy))
            }
            check(.vf2())
            check(.weisfeilerLehman())
            check(.enhancedWeisfeilerLehman())
        }

        @Test
        func refinementReplaysOriginalEdgesInRowOrder() {
            let rows = [[2, 1, 2], [2], [], [4], [5], [6], []]
            let first = Input(rows)
            let second = Input(rows)
            var examined: [Int] = []
            var iterations = 0
            let result = first.findIsomorphism(
                to: second,
                using: .weisfeilerLehman().observing { event in
                    switch event {
                        case .edgeExamined(let edge): examined.append(edge)
                        case .iterationCompleted: iterations += 1
                        default: break
                    }
                }
            )
            #expect(result == Dictionary(uniqueKeysWithValues: zip(rows.indices, rows.indices)))
            #expect(iterations >= 4)
            #expect(examined == Array(repeating: Array(first.arcs.indices), count: iterations).flatMap { $0 })
            #expect(first.reads == Array(rows.indices))
            #expect(second.reads == Array(rows.indices))
        }
    }
#endif
