#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct EigenvectorScaleTests {
        @Test(arguments: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude])
        func weakLoopsSurviveAnUnrelatedHeavyEdge(unit: Double) {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let sink = graph.addVertex()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let isolated = graph.addVertex()
            graph.addEdge(from: source, to: sink)
            graph.addEdge(from: a, to: a)
            graph.addEdge(from: b, to: b)
            graph.addEdge(from: b, to: b)
            graph.addEdge(from: isolated, to: isolated)

            var reads = 0
            var steps: [[AdjacencyList.VertexDescriptor: Double]] = []
            typealias Cases = EigenvectorCentrality<AdjacencyList>.EventCases
            let result = graph.centrality(
                using: .eigenvector(maxIterations: 2, tolerance: 0)
                    .weighted(
                        by: .edge { edge in
                            reads += 1
                            switch graph.source(of: edge) {
                                case source: return Double.greatestFiniteMagnitude
                                case a, b: return unit
                                default: return 0
                            }
                        }
                    )
                    .observing(Cases.iterationFinished) { steps.append($0.values) }
            )

            // The heavy edge dominates only the first product. Both loop vertices retain the shift.
            #expect(steps.first == [source: 0, sink: 1, a: 0.5, b: 0.5, isolated: 0])
            // The source is now unsupported. The parallel loops give b twice the contribution of a.
            let expected = [source: 0.0, sink: 0, a: 2.0 / 3, b: 1, isolated: 0]
            #expect(result.values == expected)
            #expect(steps.count == 2 && steps.last == result.values)
            #expect(reads == 5)
        }

        @Test(arguments: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude])
        func weakSelfLoopContinuesToSupportItsSource(strength: Double) {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let sink = graph.addVertex()
            graph.addEdge(from: source, to: sink)
            graph.addEdge(from: source, to: source)
            let result = graph.centrality(
                using: .eigenvector(maxIterations: 60, tolerance: 0)
                    .weighted(by: .edge { graph.destination(of: $0) == sink ? 1 : strength })
            )

            // In both cases the loop contribution rounds away in the shift.
            // Halving a normal strength 60 times also takes its product below Double's range.
            let expected = Double(sign: .plus, exponent: -60, significand: 1)
            #expect(result.values == [source: expected, sink: 1])
        }

        @Test func aScoreThatRoundsToZeroStillFeedsItsSink() {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let sink = graph.addVertex()
            graph.addEdge(from: source, to: source)
            graph.addEdge(from: source, to: sink)

            let result = graph.centrality(
                using: .eigenvector(maxIterations: 1100, tolerance: 0)
                    .weighted(by: .edge { graph.destination(of: $0) == sink ? .greatestFiniteMagnitude : .leastNonzeroMagnitude })
            )

            // Both products have the same source. Their ratio is independent
            // of its score, even when that score rounds to zero for the caller.
            #expect(result.values == [source: 0, sink: 1])
        }

        @Test func weakLoopsRecoverTheirRelativeScoresAfterALongPathEnds() {
            var graph = AdjacencyList()
            let path = (0 ... 1080).map { _ in graph.addVertex() }
            for (u, v) in zip(path, path.dropFirst()) { graph.addEdge(from: u, to: v) }
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: a)
            graph.addEdge(from: b, to: b)
            graph.addEdge(from: path[0], to: b)

            let result = graph.centrality(
                using: .eigenvector(maxIterations: path.count, tolerance: 0)
                    .weighted(
                        by: .edge { edge in
                            graph.source(of: edge) == graph.destination(of: edge) ? 1 : 0x1p60
                        }
                    )
            )

            // Only b gets a strong contribution on the first step. Both scores
            // then halve below Double's range before the last path edge drops out.
            #expect(result.values[a] == 0.5)
            #expect(result.values[b] == 1)
            #expect(result.values[path[1080]] == 0)
        }

        @Test(arguments: [24, 1080])
        func weakLoopOutlastsAPathWithAStrongFinalLink(length: Int) {
            var graph = AdjacencyList()
            let path = (0 ... length).map { _ in graph.addVertex() }
            for (u, v) in zip(path, path.dropFirst()) { graph.addEdge(from: u, to: v) }
            let loop = graph.addVertex()
            graph.addEdge(from: loop, to: loop)

            // The loop is the only cycle, so it alone has a positive score at convergence.
            // A small change far from the sink can still remove its last incoming contribution.
            typealias Cases = EigenvectorCentrality<AdjacencyList>.EventCases
            var reported: [Int] = []
            // In the long case the loop's score rounds to zero before it recovers.
            let strong = length == 24 ? 0x1p50 : Double.greatestFiniteMagnitude
            let weak = length == 24 ? 1.0 : Double.leastNormalMagnitude
            let strategy = EigenvectorCentrality<AdjacencyList>(maxIterations: max(100, path.count + 1))
                .weighted(by: .edge { graph.destination(of: $0) == path.last ? strong : weak })
            let result = graph.centrality(using: strategy.observing(Cases.converged) { reported.append($0.iteration) })

            #expect(result.values[loop] == 1)
            #expect(path.allSatisfy { result.values[$0] == 0 })
            #expect(reported == [path.count])
            #expect(graph.centrality(using: strategy).values == result.values)
        }

        @Test func aWeakLinkLosesSupportWhenItsSourceDoes() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)

            var steps: [[AdjacencyList.VertexDescriptor: Double]] = []
            typealias Cases = EigenvectorCentrality<AdjacencyList>.EventCases
            let result = graph.centrality(
                using: .eigenvector(maxIterations: 4, tolerance: 0)
                    .weighted(by: .edge { graph.source(of: $0) == a ? .greatestFiniteMagnitude : .leastNonzeroMagnitude })
                    .observing(Cases.iterationFinished) { steps.append($0.values) }
            )

            let zero = [a: 0.0, b: 0, c: 0]
            #expect(steps == [[a: 0, b: 1, c: 0.5], [a: 0, b: 0, c: 1], zero, zero])
            #expect(result.values == zero)
        }
    }
#endif
