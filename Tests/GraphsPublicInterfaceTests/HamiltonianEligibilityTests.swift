#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct HamiltonianEligibilityTests {
        final class Input: BidirectionalGraph, VertexListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let arcs: [(Int, Int)]
            let countIsStored: Bool
            var listing = [1, 0, 2]
            var listings = 0
            var outgoing: [Int] = []
            var incoming: [Int] = []

            init(_ arcs: [(Int, Int)], countIsStored: Bool = false) {
                self.arcs = arcs
                self.countIsStored = countIsStored
            }
            var vertexCount: Int { countIsStored ? listing.count : vertices().count }
            func vertices() -> [Int] {
                listings += 1
                return listings == 1 ? listing : []
            }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { outgoing.append(vertex) }
                return outgoing.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            }
            func incomingEdges(of vertex: Int) -> [Int] {
                defer { incoming.append(vertex) }
                return incoming.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].1 == vertex }
            }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
        }

        static let ring = [(0, 1), (1, 2), (2, 0)]
        static let chain = [(0, 1), (1, 2)]

        @Test func selectingQueriesLeavesSinglePassRowsForTheSearch() {
            let input = Input(Self.chain)
            let queries: HamiltonianQueries<Input> = input.hamiltonian
            #expect(input.listings == 0)
            #expect(input.outgoing.isEmpty && input.incoming.isEmpty)
            #expect(queries.path(from: 0, to: 2)?.vertices == [0, 1, 2])
            #expect(input.listings == 1)
        }

        @Test func conditionsRequireActualNeighbors() {
            #expect(!Input([]).hamiltonian.satisfiesDirac())
            #expect(!Input([]).hamiltonian.satisfiesOre())
            #expect(!Input(Self.ring).hamiltonian.satisfiesDirac())
            #expect(!Input(Self.ring).hamiltonian.satisfiesOre())
            #expect(Input(Self.ring, countIsStored: true).undirected().hamiltonian.satisfiesDirac())
            #expect(Input(Self.ring, countIsStored: true).undirected().hamiltonian.satisfiesOre())
            let loops = [(0, 0), (1, 1), (2, 2), (0, 1), (0, 1)]
            #expect(!Input(loops).hamiltonian.satisfiesDirac())
            #expect(!Input(loops).hamiltonian.satisfiesOre())
        }

        @Test func repeatedVerticesDoNotRaiseTheDegreeThreshold() {
            func triangle() -> Input {
                let input = Input(Self.ring + [(1, 0), (2, 1), (0, 2)])
                input.listing = [1, 0, 1, 2, 0]
                return input
            }

            let dirac = triangle()
            let ore = triangle()
            #expect(dirac.hamiltonian.satisfiesDirac())
            #expect(ore.hamiltonian.satisfiesOre())
            for input in [dirac, ore] {
                #expect(input.listings == 1)
                #expect(input.outgoing == [1, 0, 2])
                #expect(input.incoming == [1, 0, 2])
            }
        }

        @Test(arguments: [false, true])
        func decisionsAgreeWithTheWalks(countIsStored: Bool) {
            #expect(!Input([], countIsStored: countIsStored).hamiltonian.hasCycle())
            #expect(!Input([], countIsStored: countIsStored).hamiltonian.hasPath())
            #expect(!Input(Self.chain, countIsStored: countIsStored).hamiltonian.hasCycle())
            #expect(Input(Self.chain, countIsStored: countIsStored).hamiltonian.hasPath())
            #expect(Input(Self.ring, countIsStored: countIsStored).hamiltonian.hasCycle())
            #expect(Input(Self.chain, countIsStored: countIsStored).undirected().hamiltonian.hasPath())
            #expect(!Input(Self.chain, countIsStored: countIsStored).undirected().hamiltonian.hasCycle())
        }

        @Test func usingNamesTheSearch() {
            #expect(Input(Self.ring).hamiltonian.hasCycle(using: .backtracking()))
            #expect(Input(Self.chain).hamiltonian.hasPath(using: .heuristic()))
            #expect(!Input(Self.chain).hamiltonian.hasCycle(using: .backtracking(), diracAlgorithm: .standard(), oreAlgorithm: .standard()))
        }

        @Test func aSuccessfulConditionSkipsRemainingStages() {
            let input = Input(Self.ring + [(1, 0), (2, 1), (0, 2)])
            var checked: [Int] = []
            let exists = input.hamiltonian.hasPath(
                using: BacktrackingHamiltonianPath<Input>().observing { _ in Issue.record("Unexpected path search") },
                diracAlgorithm: DiracProperty<Input>().observing { event in
                    if case .vertexDegreeChecked(let vertex, _, _) = event { checked.append(vertex) }
                },
                oreAlgorithm: OreProperty<Input>().observing { _ in Issue.record("Unexpected Ore check") }
            )
            #expect(exists)
            #expect(checked == [1, 0, 2])
            #expect(input.listings == 1)
        }

        @Test(arguments: ["Dirac", "Ore", "search"])
        func cancellingAStageStopsTheDecision(stop: String) async {
            await Task {
                let input = Input(Self.chain)
                var stages: [String] = []
                func record(_ stage: String) {
                    stages.append(stage)
                    if stage == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? input.withTaskCancellation { graph in
                    typealias View = CancellableGraphView<Input>
                    let exists = graph.hamiltonian.hasPath(
                        using: BacktrackingHamiltonianPath<View>().observing { _ in record("search") },
                        diracAlgorithm: DiracProperty<View>().observing { _ in record("Dirac") },
                        oreAlgorithm: OreProperty<View>().observing { _ in record("Ore") }
                    )
                    #expect(!exists)
                    return exists
                }
                #expect(result == nil)
                #expect(stages.last == stop && stages.filter { $0 == stop }.count == 1)
                #expect(Input(Self.chain).hamiltonian.hasPath())
            }.value
        }

        @Test func exactFallbackExaminesOriginalParallelEdgesInOrder() {
            let input = Input(Self.ring + [(1, 2)])
            var examined: [Int] = []
            let exists = input.hamiltonian.hasCycle(
                using: BacktrackingHamiltonianPath<Input>().observing { event in
                    if case .edgeExamined(let edge) = event { examined.append(edge) }
                }
            )
            #expect(exists)
            #expect(examined == [1, 3, 2])
            #expect(input.outgoing.sorted() == [0, 1, 2])
        }

        @Test func observedChecksAndFallbackUseTheSameInput() {
            let input = Input(Self.ring)
            var stages: [String] = []
            let exists = input.hamiltonian.hasCycle(
                using: HeuristicHamiltonianPath<Input>().observing { event in
                    if case .vertexAddedToPath(let vertex) = event { stages.append(String(vertex)) }
                },
                diracAlgorithm: DiracProperty<Input>().observing { event in
                    if case .vertexDegreeTooLow = event { stages.append("Dirac") }
                },
                oreAlgorithm: OreProperty<Input>().observing { event in
                    if case .degreeSumTooLow = event { stages.append("Ore") }
                }
            )
            #expect(exists)
            #expect(stages == ["Dirac", "Ore", "1", "2", "0", "1"])
            #expect(input.listings == 1)
            #expect(input.outgoing.sorted() == [0, 1, 2])
            #expect(input.incoming.count == Set(input.incoming).count)
        }
    }
#endif
