#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct CentralityInterruptionTests {
        final class Input: IncidenceGraph, VertexListGraph {
            var degrees: [Int] = []
            var accessesAfterCancellation = 0
            var cancelDegree = false
            var cancelSource = false
            var sourceReads = 0

            var cancelVertex = false
            var cancelEdge = false
            func vertices() -> AnyIterator<Int> {
                var cursor = (0 ..< 4).makeIterator()
                return AnyIterator {
                    if self.cancelVertex { withUnsafeCurrentTask { $0?.cancel() } }
                    return cursor.next()
                }
            }

            var vertexCount: Int { 4 }

            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                var cursor = CollectionOfOne(vertex).makeIterator()
                return AnyIterator {
                    if self.cancelEdge { withUnsafeCurrentTask { $0?.cancel() } }
                    return cursor.next()
                }
            }

            func outDegree(of vertex: Int) -> Int {
                degrees.append(vertex)
                if cancelDegree { withUnsafeCurrentTask { $0?.cancel() } }
                return 1
            }

            func destination(of edge: Int) -> Int? {
                if Task.isCancelled { accessesAfterCancellation += 1 }
                return (edge + 1) % 4
            }

            func source(of edge: Int) -> Int? {
                if Task.isCancelled { accessesAfterCancellation += 1 }
                sourceReads += 1
                if cancelSource { withUnsafeCurrentTask { $0?.cancel() } }
                return edge
            }
        }

        enum Measure: CaseIterable {
            case degree, closeness, betweenness

            func scores<G: IncidenceGraph & VertexListGraph>(_ graph: G, step: @escaping () -> Void) -> CentralityResult<Int>
            where G.VertexDescriptor == Int {
                switch self {
                    case .degree: graph.centrality(using: .degree().observing { _ in step() })
                    case .closeness: graph.centrality(using: .closeness().observing { _ in step() })
                    case .betweenness: graph.centrality(using: .betweenness().observing { _ in step() })
                }
            }
        }

        @Test(arguments: Measure.allCases, [1, 2, 5])
        func cancellationDiscardsEarlierScores(measure: Measure, stop: Int) async {
            await Task {
                let input = Input()
                var events = 0
                let completed = try? input.withTaskCancellation { graph in
                    let scores = measure.scores(graph) {
                        events += 1
                        if events == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    #expect(!scores.isComplete)
                    #expect(scores.values.isEmpty)
                    return true
                }
                #expect(completed == nil)
                #expect(events == stop)
                if measure == .degree { #expect(input.degrees.count == stop / 2) }
                let complete = measure.scores(Input()) {}
                #expect(complete.isComplete)
                #expect(complete.values.count == 4)
            }.value
        }

        @Test(arguments: [Measure.closeness, .betweenness], [true, false])
        func cancellationInsideNextDiscardsTheLastElement(measure: Measure, listing: Bool) async {
            await Task {
                let input = Input()
                input.cancelVertex = listing
                input.cancelEdge = !listing
                var events = 0
                let completed = try? input.withTaskCancellation { graph in
                    let scores = measure.scores(graph) { events += 1 }
                    #expect(!scores.isComplete)
                    #expect(scores.values.isEmpty)
                    return true
                }
                #expect(completed == nil && events == 0)
                #expect(input.accessesAfterCancellation == 0)
            }.value
        }

        @Test func cancelledDegreeIsNeverAnnounced() async {
            await Task {
                let input = Input()
                input.cancelDegree = true
                var events = 0
                let completed = try? input.withTaskCancellation { graph in
                    let scores = Measure.degree.scores(graph) { events += 1 }
                    #expect(!scores.isComplete)
                    #expect(scores.values.isEmpty)
                    return true
                }
                #expect(completed == nil && input.degrees == [0] && events == 1)
            }.value
        }

        @Test func interruptionDuringPredecessorValidationStopsEndpointReads() async {
            await Task {
                let input = Input()
                input.cancelSource = true
                let completed = try? input.withTaskCancellation { graph in
                    let scores = graph.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors()))
                    #expect(!scores.isComplete)
                    #expect(scores.values.isEmpty)
                    return true
                }
                #expect(completed == nil && input.sourceReads == 1)
                #expect(input.accessesAfterCancellation == 0)
            }.value
        }
    }
#endif
