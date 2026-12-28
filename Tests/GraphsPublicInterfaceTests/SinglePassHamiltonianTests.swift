#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct SinglePassHamiltonianTests {
        final class Input: IncidenceGraph, VertexListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int

            let listing: [Int]
            let arcs: [(Int, Int)]
            var listings = 0
            var rows: [Int] = []
            var reads: [Int] = []
            var onRead: ((Int) -> Void)?

            init(_ listing: [Int], _ arcs: [(Int, Int)]) {
                self.listing = listing
                self.arcs = arcs
            }
            func vertices() -> [Int] {
                listings += 1
                return listings == 1 ? listing : []
            }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { rows.append(vertex) }
                return rows.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? {
                reads.append(edge)
                onRead?(edge)
                return arcs[edge].1
            }
        }

        @Test func retriesStartsWithoutLosingEarlierRows() {
            func check(_ strategy: some HamiltonianPathAlgorithm<Input>) {
                let input = Input([1, 2, 0], [(0, 1), (1, 2), (0, 1)])
                let path = input.hamiltonian.path(using: strategy)
                #expect(path?.vertices == [0, 1, 2])
                #expect(path?.edges == [0, 1])
                #expect(input.listings == 1)
                #expect(input.rows.sorted() == [0, 1, 2])
                #expect(input.reads.sorted() == [0, 1, 2])
            }
            check(.backtracking())
            check(.heuristic())
            check(.heuristic(.nearestNeighbor))
            check(.backtracking().orderingCandidates(by: >))
        }

        @Test func fixedStartsPreserveParallelEdgesAndBacktrackFromAnEarlyTarget() {
            let arcs = [(0, 2), (0, 1), (0, 1), (1, 2)]
            let input = Input([0, 1, 2], arcs)
            var examined: [Int] = []
            let path = input.hamiltonian.path(
                from: 0,
                to: 2,
                using: .backtracking().observing(.edgeExamined) { examined.append($0) }
            )
            #expect(path?.vertices == [0, 1, 2])
            #expect(path?.edges == [1, 3])
            #expect(examined == [0, 1, 2, 3])
            #expect(input.rows == [0, 1])
            #expect(input.reads == [0, 1, 2, 3])

            let ordered = Input([0, 1, 2], arcs)
            let other = ordered.hamiltonian.path(from: 0, using: .backtracking().orderingCandidates(by: <))
            #expect(other?.edges == [1, 3])
            #expect(ordered.rows == [0, 1])
        }

        @Test func parallelEdgesDoNotRepeatDeadEnds() {
            let arcs = [(0, 1), (0, 2), (0, 1), (1, 3), (1, 3), (2, 3)]
            var edges: [Int] = []
            var added: [Int] = []
            func check(_ strategy: some HamiltonianPathAlgorithm<Input>) {
                edges = []
                added = []
                let input = Input([0, 1, 2, 3], arcs)
                #expect(input.hamiltonian.path(from: 0, using: strategy) == nil)
                #expect(edges.sorted() == Array(arcs.indices))
                // Vertex 3 must still be tried under both distinct prefixes.
                #expect(added.sorted() == [0, 1, 2, 3, 3])
            }
            check(
                BacktrackingHamiltonianPath<Input>()
                    .observing(.edgeExamined) { edges.append($0) }
                    .observing(BacktrackingHamiltonianPath<Input>.EventCases.vertexAddedToPath) { added.append($0) }
            )
            #expect(edges == [0, 2, 3, 4, 1, 5])
            func heuristic(_ strategy: HeuristicHamiltonianPath<Input>) {
                check(
                    strategy.observing(.edgeExamined) { edges.append($0) }
                        .observing(HeuristicHamiltonianPath<Input>.EventCases.vertexAddedToPath) { added.append($0) }
                )
            }
            heuristic(.init())
            heuristic(.init(heuristic: .random))
            heuristic(BacktrackingHamiltonianPath<Input>().orderingCandidates(by: >))
        }

        @Test func parallelEdgesDoNotRestartAnUnclosableCycle() {
            let input = Input([0, 1, 2], [(0, 1), (0, 1), (1, 2), (1, 2)])
            var added: [Int] = []
            let cycle = input.hamiltonian.cycle(
                using: BacktrackingHamiltonianPath<Input>().observing(BacktrackingHamiltonianPath<Input>.EventCases.vertexAddedToPath) { added.append($0) }
            )
            #expect(cycle == nil)
            #expect(added == [0, 1, 2, 1, 2, 2])
        }

        @Test func degreeOrderingStillCountsParallelEdges() {
            let input = Input([0, 1, 2], [(0, 1), (0, 2), (1, 2), (1, 2), (2, 1)])
            let path = input.hamiltonian.path(from: 0, using: .heuristic())
            #expect(path?.vertices == [0, 2, 1])
            #expect(path?.edges == [1, 4])
        }

        @Test func keepsTheClosingEdgeOfACycle() {
            func check(_ strategy: some HamiltonianCycleAlgorithm<Input>) {
                let input = Input([1, 0, 2], [(1, 0), (0, 2), (2, 1), (2, 1)])
                let cycle = input.hamiltonian.cycle(using: strategy)
                #expect(cycle?.vertices == [1, 0, 2, 1])
                #expect(cycle?.edges == [0, 1, 2])
                #expect(input.listings == 1)
                #expect(input.rows.sorted() == [0, 1, 2])
                let loop = Input([0], [(0, 0)])
                #expect(loop.hamiltonian.cycle(using: strategy)?.edges == [0])
            }
            check(.backtracking())
            check(.heuristic(.degreeBased))
            check(.heuristic(.random))
        }

        @Test func fixedEndpointsMustBelongToTheListing() {
            let singleton = Input([0], [])
            #expect(singleton.hamiltonian.path(from: 7, using: .backtracking()) == nil)
            #expect(singleton.rows.isEmpty)
            let graph = Input([0, 1], [(0, 7), (0, 1)])
            #expect(graph.hamiltonian.path(from: 0, to: 7, using: .heuristic()) == nil)
            #expect(graph.rows.isEmpty)
            let valid = Input([0, 1], [(0, 7), (0, 1)])
            #expect(valid.hamiltonian.path(from: 0, using: .backtracking())?.edges == [1])
            let trivial = Input([0], [])
            #expect(trivial.hamiltonian.path(from: 0, using: .backtracking())?.vertices == [0])
            #expect(trivial.rows.isEmpty)
        }
    }
#endif
