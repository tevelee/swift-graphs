#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct EigenvectorRowTests {
        final class Input: BidirectionalGraph, VertexListGraph {
            let arcs = [(0, 0), (0, 1), (0, 1), (1, 0), (1, 2), (2, 0)]
            var order = [2, 3, 0, 1]
            var listings = 0
            var incoming: [Int] = []
            var outgoing: [Int] = []
            var sources: [Int] = []
            var onSource: (() -> Void)?

            func vertices() -> [Int] {
                listings += 1
                return listings == 1 ? order : []
            }

            func incomingEdges(of vertex: Int) -> AnyIterator<Int> {
                defer { incoming.append(vertex) }
                let row = incoming.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].1 == vertex }
                return AnyIterator(row.makeIterator())
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { outgoing.append(vertex) }
                return outgoing.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            }

            func source(of edge: Int) -> Int? {
                sources.append(edge)
                onSource?()
                return arcs[edge].0
            }

            func destination(of edge: Int) -> Int? { arcs[edge].1 }
            func inDegree(of vertex: Int) -> Int { Array(incomingEdges(of: vertex)).count }
        }

        // Hide incoming edges, even when a caller knows the concrete type.
        struct Outgoing: IncidenceGraph, VertexListGraph {
            let input: Input
            var onDestination: (() -> Void)?

            func vertices() -> [Int] { input.vertices() }
            func outgoingEdges(of vertex: Int) -> [Int] { input.outgoingEdges(of: vertex) }
            func source(of edge: Int) -> Int? { input.source(of: edge) }
            func destination(of edge: Int) -> Int? {
                onDestination?()
                return input.destination(of: edge)
            }
        }

        @Test(arguments: [false, true])
        func outgoingRowsMatchNativeIncomingRows(weighted: Bool) {
            func scores<G: IncidenceGraph & VertexListGraph>(_ graph: G, reads: @escaping (Int) -> Void) -> [Int: Double]
            where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                let algorithm = EigenvectorCentrality<G>(maxIterations: 4, tolerance: 0)
                guard weighted else { return graph.centrality(using: algorithm).values }
                let strength = CostDefinition<G, Double>.edge { edge in
                    reads(edge)
                    return [2, 0, 4, 1, 3, 5][edge]
                }
                return graph.centrality(using: algorithm.weighted(by: strength)).values
            }

            let native = Input()
            let input = Input()
            input.order = [2, 3, 2, 0, 1, 0]
            var reads: [Int] = []
            let expected = scores(native) { _ in }
            let actual = scores(Outgoing(input: input)) { reads.append($0) }
            #expect(actual == expected && actual.count == 4)
            #expect(native.outgoing.isEmpty && native.incoming == native.order)
            #expect(input.listings == 1 && input.outgoing == native.order)
            #expect(reads.sorted() == (weighted ? Array(input.arcs.indices) : []))
        }

        @Test func outgoingRowsWaitForTheFirstIteration() {
            let input = Input()
            let result = Outgoing(input: input).centrality(using: .eigenvector(maxIterations: 0))
            #expect(result.values.count == 4)
            #expect(input.outgoing.isEmpty)
        }

        @Test func cancellationDuringOutgoingIndexingStopsBeforeStrengths() async {
            await Task {
                let input = Input()
                var destinations = 0
                var strengths = 0
                let graph = Outgoing(input: input) {
                    destinations += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { view in
                        _ = view.centrality(
                            using: .eigenvector().weighted(
                                by: .edge { _ in
                                    strengths += 1
                                    return 1
                                }
                            )
                        )
                    }
                }
                #expect(destinations == 1 && input.outgoing == [2])
                #expect(strengths == 0)
            }.value
        }

        @Test func unweightedAndUnitStrengthStepsAgree() {
            let plain = Input()
            let weighted = Input()
            var reads: [Int] = []
            var steps: [[Int: Double]] = []
            typealias Cases = EigenvectorCentrality<Input>.EventCases
            let observed = EigenvectorCentrality<Input>(maxIterations: 4, tolerance: 0)
                .observing(Cases.iterationFinished) { steps.append($0.values) }
            let actual = plain.centrality(using: observed)
            var weightedSteps: [[Int: Double]] = []
            let unit = EigenvectorCentrality<Input>(maxIterations: 4, tolerance: 0)
                .weighted(
                    by: .edge { edge in
                        reads.append(edge)
                        return 1
                    }
                ).observing(Cases.iterationFinished) { weightedSteps.append($0.values) }
            let expected = weighted.centrality(using: unit)
            let first: [Int: Double] = [0: 1, 1: (1 + 2.0 / 3) / 2, 2: 2.0 / 3, 3: 0]
            #expect(steps.first == first)
            #expect(steps.count == 4 && steps == weightedSteps)
            #expect(actual.values == expected.values && actual.values == steps.last)
            #expect(actual.values[0] == 1)
            for graph in [plain, weighted] {
                #expect(graph.listings == 1 && graph.incoming == graph.order)
                #expect(graph.sources == [4, 0, 3, 5, 1, 2] && graph.outgoing.isEmpty)
            }
            #expect(reads == weighted.sources)
        }

        @Test func reversedUsesOriginalOutgoingIncidences() {
            let input = Input()
            let result = input.reversed().centrality(using: .eigenvector(maxIterations: 3, tolerance: 0))
            #expect(result.values[0] == 1 && result.values[3] == 0)
            #expect(input.outgoing == input.order && input.incoming.isEmpty)
        }

        @Test(arguments: [-1, 0])
        func noIterationsNeedNoRowsOrStrengths(limit: Int) {
            let input = Input()
            var events = 0
            var reads = 0
            let result = input.centrality(
                using: .eigenvector(maxIterations: limit)
                    .weighted(
                        by: .edge { _ in
                            reads += 1
                            return 1
                        }
                    ).observing { _ in events += 1 }
            )
            #expect(result.values == [0: 1, 1: 1, 2: 1, 3: 1])
            #expect(input.incoming.isEmpty && reads == 0 && events == 0)
        }
    }
#endif
