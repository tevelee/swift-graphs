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

        @Test func unweightedAndUnitStrengthStepsAgree() {
            let plain = Input()
            let weighted = Input()
            var reads: [Int] = []
            var steps: [[Int: Double]] = []
            typealias Cases = EigenvectorCentralityAlgorithm<Input>.EventCases
            let observed = EigenvectorCentralityAlgorithm<Input>(maxIterations: 4, tolerance: 0)
                .observing(Cases.iterationFinished) { steps.append($0.values) }
            let actual = plain.centrality(using: observed)
            var weightedSteps: [[Int: Double]] = []
            let unit = EigenvectorCentralityAlgorithm<Input>(maxIterations: 4, tolerance: 0)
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
