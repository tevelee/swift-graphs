#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct BoundedRelaxationTests {
        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        enum Query: CaseIterable { case visits, nearestSource, allPredecessors }

        @Test(arguments: Query.allCases, [false, true])
        func interruptedPredecessorDoesNotReportRelaxation(_ query: Query, binary: Bool) async {
            func run(interruptAt: Int?) async -> Int {
                await Task {
                    typealias Input = InlineGraph<Vertex, SimpleEdge<Vertex>>
                    let source = Vertex()
                    let target = Vertex()
                    let other = Vertex()
                    let input = Input(vertices: [source, other, target], edges: [(source, target)])
                    var hashes = 0
                    var events = 0
                    let result = try? input.withTaskCancellation { graph in
                        let weight = CostDefinition<CancellableGraphView<Input>, Int>.edge { _ in
                            let countHash = {
                                hashes += 1
                                if hashes == interruptAt { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                            source.onHash = countHash
                            target.onHash = countHash
                            return 1
                        }
                        let strategy: Dial<CancellableGraphView<Input>> =
                            binary ? .zeroOneBFS(weight: weight) : .dial(maximumEdgeWeight: 1, weight: weight)
                        func record() {
                            source.onHash = nil
                            target.onHash = nil
                            events += 1
                        }
                        switch query {
                            case .visits:
                                _ = Array(graph.search(from: source, using: strategy.observing(.edgeRelaxed) { _ in record() }))
                            case .nearestSource:
                                _ = Array(graph.search(fromAnyOf: [source, other], using: strategy.observing(.edgeRelaxed) { _ in record() }))
                            case .allPredecessors:
                                _ = graph.shortestPaths(from: source, using: strategy.recordingAllPredecessors().observing(.edgeRelaxed) { _ in record() })
                        }
                        return true
                    }
                    #expect((result == nil) == (interruptAt != nil))
                    #expect(events == (interruptAt == nil ? 1 : 0))
                    return hashes
                }.value
            }

            // Measure the vertex lookups between the weight read and the first relaxation.
            // Dictionary storage can change how often the descriptor is hashed.
            let count = await run(interruptAt: nil)
            #expect(count > 0)
            for index in 0 ..< count {
                _ = await run(interruptAt: index + 1)
            }
        }
    }
#endif
