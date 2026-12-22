#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Testing

    @testable import Graphs

    struct EigenvectorStorageTests {
        @Test(arguments: [0.0, Double.leastNonzeroMagnitude, 2.0, Double.greatestFiniteMagnitude])
        func uniformStrengthsNeedNoWeightBuffer(value: Double) throws {
            let input = [0, value, value, 0, value, value]
            let (rows, weights) = try indexed(input)
            #expect(weights.isEmpty)
            #expect(rows.neighbors.count == (value == 0 ? 0 : 4))
        }

        @Test func firstDifferentStrengthRestoresOnlyPositiveIncidences() throws {
            let (rows, weights) = try indexed([0, 2, 2, 0, 4, 1])
            #expect(rows.neighbors.count == 4)
            #expect(weights == [0.5, 0.5, 1, 0.25])
        }

        private func indexed(_ strengths: [Double]) throws -> (CentralityRows, [Double]) {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            for _ in strengths { graph.addEdge(from: a, to: b) }
            var reads = 0
            var computation = EigenvectorCentralityRun(on: graph, maxIterations: 1, tolerance: 0)
            computation.strength = .edge { _ in
                defer { reads += 1 }
                return strengths[reads]
            }
            let result = try #require(computation.incomingRows(graph.centralityIndex()))
            #expect(reads == strengths.count)
            return (result.rows, result.weights)
        }
    }
#endif
