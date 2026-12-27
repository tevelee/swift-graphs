#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SimplePathInterruptionTests {
        enum Stop: CaseIterable {
            case before, edge, destination, policy
        }

        final class Input: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var rows: [Int] = []
            var late: [String] = []
            var stop: Stop?

            func record(_ point: Stop) {
                if Task.isCancelled { late.append(String(describing: point)) }
                if point == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }

            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                rows.append(vertex)
                var iterator = (vertex == 0 ? [1, 2] : (vertex == 1 ? [3] : [])).makeIterator()
                return AnyIterator {
                    self.record(.edge)
                    return iterator.next()
                }
            }

            func outDegree(of vertex: Int) -> Int { vertex == 0 ? 2 : (vertex == 1 ? 1 : 0) }
            func source(of edge: Int) -> Int? { edge == 3 ? 1 : 0 }
            func destination(of edge: Int) -> Int? {
                record(.destination)
                return edge == 3 ? 2 : edge
            }
        }

        @Test(arguments: Stop.allCases, [1, 2])
        func cancellationStopsBothYieldAndDescent(stop: Stop, target: Int) async {
            await Task {
                let input = Input()
                input.stop = stop
                let completed = try? input.withTaskCancellation { graph in
                    let strategy = DepthFirstAllPaths<CancellableGraphView<Input>>()
                        .allowingTraversal { _ in
                            input.record(.policy)
                            return true
                        }
                        .allowingTraversal { _ in
                            input.record(.policy)
                            return true
                        }
                    let paths = graph.allPaths(from: 0, to: target, using: strategy)
                    input.record(.before)
                    var iterator = paths.makeIterator()
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                    return true
                }
                #expect(completed == nil)
                #expect(input.rows == (stop == .before ? [] : [0]))
                #expect(input.late.isEmpty)
            }.value
        }

        private final class Vertex: Hashable {
            var compare: (() -> Void)?
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool {
                lhs.compare?()
                return lhs === rhs
            }

            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test func aCancelledComparisonSkipsTheVisitedSet() async {
            await Task {
                let start = Vertex()
                let next = Vertex()
                let input = InlineGraph(edges: [(start, next)])
                var lateHashes = 0
                try? input.withTaskCancellation { graph in
                    var iterator = graph.allPaths(from: start, to: Vertex()).makeIterator()
                    next.compare = { withUnsafeCurrentTask { $0?.cancel() } }
                    next.onHash = { if Task.isCancelled { lateHashes += 1 } }
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                }
                #expect(Task.isCancelled)
                #expect(lateHashes == 0)
            }.value
        }

        @Test func aPermittedStepKeepsItsDestinationDecision() async {
            await Task {
                let start = Vertex()
                let end = Vertex()
                let graph = InlineGraph(edges: [(start, end)])
                try? graph.withTaskCancellation { input in
                    let paths = input.allPaths(
                        from: start,
                        to: end,
                        using: .dfs().allowingTraversal { _ in
                            end.compare = { withUnsafeCurrentTask { $0?.cancel() } }
                            return true
                        }
                    )
                    var iterator = paths.makeIterator()
                    let path = iterator.next()
                    #expect(path != nil)
                    #expect(!Task.isCancelled)
                }
            }.value
        }

        @Test func anInterruptedRowDoesNotHashTheVertexToBacktrack() async {
            await Task {
                let start = Vertex()
                var lateHashes = 0
                start.onHash = { if Task.isCancelled { lateHashes += 1 } }
                let input = LazyIncidenceGraph(neighbors: { (_: Vertex) in
                    AnyIterator<Vertex> {
                        withUnsafeCurrentTask { $0?.cancel() }
                        return nil
                    }
                })
                try? input.withTaskCancellation { graph in
                    var iterator = graph.allPaths(from: start, to: Vertex()).makeIterator()
                    #expect(iterator.next() == nil)
                }
                #expect(Task.isCancelled)
                #expect(lateHashes == 0)
            }.value
        }

        @Test(arguments: [-1, 0])
        func noEdgeFitsTheLimit(limit: Int) {
            let input = Input()
            #expect(Array(input.allPaths(from: 0, to: 1, maxLength: limit)).isEmpty)
            #expect(input.rows.isEmpty)
        }

        @Test func plainInputsKeepEnumerating() async {
            await Task {
                let input = Input()
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(input.allPaths(from: 0, to: 2).map(\.vertices) == [[0, 1, 2], [0, 2]])
            }.value
        }
    }
#endif
